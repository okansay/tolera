import secrets
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException, Request, status
from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import (
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    verify_password,
)
from app.db.base import get_db
from app.deps import get_current_user
from app.db.models.password_reset_token import PasswordResetToken
from app.db.models.profile import Profile
from app.db.models.user import User
from app.schemas.account_deletion import (
    AccountDeletionImmediateRequest,
    AccountDeletionImmediateResponse,
    AccountDeletionRequest,
    AccountDeletionResponse,
)
from app.schemas.auth import LoginRequest, RefreshRequest, RegisterRequest, TokenResponse
from app.schemas.password_reset import (
    ForgotPasswordRequest,
    ForgotPasswordResponse,
    ResetPasswordRequest,
    ResetPasswordResponse,
)
from app.services.mail_account_deletion import (
    send_account_deletion_admin_notice,
    send_account_deletion_confirmation,
)
from app.services.mail_password_reset import send_password_reset_email

router = APIRouter()

# How long a password-reset link stays valid.
RESET_TOKEN_TTL = timedelta(hours=1)


async def _users_by_email(db: AsyncSession, email: str) -> list[User]:
    """Büyük/küçük harf duyarsız e-posta araması.

    E-postalar artık küçük harfle kaydediliyor, ancak bu düzeltmeden önce
    "Okan@…" ve "okan@…" olarak açılmış iki ayrı hesap bulunabilir. Bu yüzden
    `lower(email)` ile ararız ve (nadiren) birden fazla sonuç dönebileceğini
    kabul ederiz — `scalar_one_or_none` burada 500 hatasına yol açardı.
    En yeni hesap önce gelir.
    """
    result = await db.execute(
        select(User)
        .where(func.lower(User.email) == email.strip().lower())
        .order_by(User.created_at.desc())
    )
    return list(result.scalars().all())


async def _authenticate(db: AsyncSession, email: str, password: str) -> User | None:
    for user in await _users_by_email(db, email):
        if verify_password(password, user.password_hash):
            return user
    return None


@router.post("/register", response_model=TokenResponse, status_code=status.HTTP_201_CREATED)
async def register(payload: RegisterRequest, db: AsyncSession = Depends(get_db)) -> TokenResponse:
    if await _users_by_email(db, payload.email):
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            "Bu e-posta zaten kayıtlı. Giriş yapmayı ya da şifreni sıfırlamayı dene.",
        )

    user = User(
        email=payload.email,
        password_hash=hash_password(payload.password),
        role=payload.role,
        language=payload.language,
    )
    db.add(user)
    await db.flush()

    profile = Profile(
        user_id=user.id,
        first_name=payload.first_name,
        last_name=payload.last_name,
        birth_date=payload.birth_date,
        gender=payload.gender,
        city=payload.city,
        province_code=payload.province_code,
        district=payload.district,
        diagnosis_year=payload.diagnosis_year,
        doctor_name=payload.doctor_name,
        doctor_email=payload.doctor_email,
        doctor_clinic=payload.doctor_clinic,
        disclaimer_accepted_at=(
            datetime.now(timezone.utc) if payload.medical_disclaimer_accepted else None
        ),
        kvkk_accepted_at=datetime.now(timezone.utc) if payload.kvkk_accepted else None,
        consent_version=payload.consent_version if payload.kvkk_accepted else None,
    )
    db.add(profile)
    await db.flush()

    if payload.study_code and payload.study_code.strip():
        # Geçersizse 422 → tüm kayıt geri alınır, kullanıcı numarayı düzeltir
        from app.services.study_enroll import enroll
        await enroll(db, user.id, payload.study_code)

    return TokenResponse(
        access_token=create_access_token(str(user.id)),
        refresh_token=create_refresh_token(str(user.id)),
    )


@router.post("/demo", response_model=TokenResponse)
async def demo_login(db: AsyncSession = Depends(get_db)) -> TokenResponse:
    """Şifresiz demo girişi (mağaza incelemesi ve tanıtım). Kurgusal veriler her gece sıfırlanır."""
    from app.services.demo import get_or_create_demo

    user = await get_or_create_demo(db)
    return TokenResponse(
        access_token=create_access_token(str(user.id)),
        refresh_token=create_refresh_token(str(user.id)),
    )


@router.delete("/me", status_code=status.HTTP_204_NO_CONTENT)
async def delete_me(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    """Uygulama içinden tek adımda hesap silme: kullanıcı, çocuk profilleri ve tüm veriler."""
    from sqlalchemy import delete as sa_delete

    from app.services.uploads import purge_user_uploads

    if current_user.parent_id:
        raise HTTPException(403, "Çocuk profili ebeveyn hesabından silinir")
    uid = current_user.id
    child_ids = (await db.execute(select(User.id).where(User.parent_id == uid))).scalars().all()
    purge_user_uploads(uid, *child_ids)
    await db.execute(sa_delete(User).where(User.parent_id == uid))
    await db.execute(sa_delete(User).where(User.id == uid))
    await db.flush()


@router.post("/login", response_model=TokenResponse)
async def login(payload: LoginRequest, db: AsyncSession = Depends(get_db)) -> TokenResponse:
    user = await _authenticate(db, payload.email, payload.password)
    if not user:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "E-posta veya şifre hatalı")
    if not user.is_active:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Hesap devre dışı")

    return TokenResponse(
        access_token=create_access_token(str(user.id)),
        refresh_token=create_refresh_token(str(user.id)),
    )


@router.post("/refresh", response_model=TokenResponse)
async def refresh(
    payload: RefreshRequest, db: AsyncSession = Depends(get_db)
) -> TokenResponse:
    try:
        data = decode_token(payload.refresh_token)
        if data.get("type") != "refresh":
            raise ValueError("Wrong token type")
        sub = data.get("sub")
        if not sub:
            raise ValueError("No subject")
    except ValueError as e:
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED, "Refresh token geçersiz veya süresi dolmuş"
        ) from e

    # Verify the user still exists and is active. Without this check, a
    # deleted account's stored refresh token keeps minting fresh access
    # tokens forever — the app shows the user as logged-in even though
    # we wiped their row in /delete-account-immediate.
    result = await db.execute(select(User).where(User.id == sub))
    user = result.scalar_one_or_none()
    if not user or not user.is_active:
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED, "Hesap bulunamadı"
        )

    return TokenResponse(
        access_token=create_access_token(sub),
        refresh_token=create_refresh_token(sub),
    )


@router.post("/forgot-password", response_model=ForgotPasswordResponse)
async def forgot_password(
    payload: ForgotPasswordRequest,
    background: BackgroundTasks,
    db: AsyncSession = Depends(get_db),
) -> ForgotPasswordResponse:
    """Sends a password-reset email if the address is registered.

    Always returns 200 with the same generic message — never revealing
    whether the email exists. Token issuance + DB write happen only when
    the user actually exists; mail dispatch runs in the background."""
    # Eski büyük/küçük harf kopyası hesaplar varsa her biri için ayrı bağlantı
    for user in await _users_by_email(db, payload.email):
        if not user.is_active:
            continue
        token = secrets.token_urlsafe(32)
        db.add(PasswordResetToken(
            user_id=user.id,
            token=token,
            expires_at=datetime.now(timezone.utc) + RESET_TOKEN_TTL,
        ))
        await db.flush()

        # Pull first name from the profile for a friendlier email
        prof_q = await db.execute(select(Profile).where(Profile.user_id == user.id))
        profile = prof_q.scalar_one_or_none()
        first_name = profile.first_name if profile else ""

        background.add_task(send_password_reset_email, user.email, first_name, token)

    return ForgotPasswordResponse()


@router.post("/reset-password", response_model=ResetPasswordResponse)
async def reset_password(
    payload: ResetPasswordRequest,
    db: AsyncSession = Depends(get_db),
) -> ResetPasswordResponse:
    now = datetime.now(timezone.utc)
    result = await db.execute(
        select(PasswordResetToken).where(
            and_(
                PasswordResetToken.token == payload.token,
                PasswordResetToken.used_at.is_(None),
                PasswordResetToken.expires_at > now,
            )
        )
    )
    reset = result.scalar_one_or_none()
    if not reset:
        raise HTTPException(
            status.HTTP_400_BAD_REQUEST,
            "Bağlantı geçersiz veya süresi dolmuş. Yeniden talep oluştur.",
        )

    user = (
        await db.execute(select(User).where(User.id == reset.user_id))
    ).scalar_one_or_none()
    if not user or not user.is_active:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Hesap bulunamadı")

    user.password_hash = hash_password(payload.new_password)
    reset.used_at = now
    await db.flush()
    return ResetPasswordResponse()


@router.post("/request-account-deletion", response_model=AccountDeletionResponse)
async def request_account_deletion(
    payload: AccountDeletionRequest,
    background: BackgroundTasks,
    request: Request,
    db: AsyncSession = Depends(get_db),
) -> AccountDeletionResponse:
    """Public-facing account-deletion request.

    Reachable without auth — Play Store requires a URL anyone can submit
    a deletion request through, even users who lost their device. Same
    enumeration-protection pattern as forgot-password: always returns
    200 with the same body, regardless of whether the email matches a
    real account. The actual deletion is processed offline within 30
    days (see privacy.html).
    """
    # Honeypot trip — pretend we did something, do nothing.
    if payload.company:
        return AccountDeletionResponse()

    # Notify the user — even non-existent addresses get the same
    # acknowledgement, so the response shape can't leak account state.
    background.add_task(
        send_account_deletion_confirmation, payload.email, payload.reason
    )

    # Always notify the admin; they decide whether to act when the
    # email matches a real account.
    ip = request.client.host if request.client else None
    user_agent = request.headers.get("user-agent")
    background.add_task(
        send_account_deletion_admin_notice,
        payload.email,
        payload.reason,
        ip,
        user_agent,
    )

    return AccountDeletionResponse()


@router.post(
    "/delete-account-immediate",
    response_model=AccountDeletionImmediateResponse,
)
async def delete_account_immediate(
    payload: AccountDeletionImmediateRequest,
    db: AsyncSession = Depends(get_db),
) -> AccountDeletionImmediateResponse:
    """Verify email + password, then immediately delete the user and
    every row that cascades from the FK chain. No reason questionnaire,
    no 30-day grace period — Apple 5.1.1(v) wants the deletion flow
    completable in one shot, and that's what reviewers want to see.

    We return 401 on bad credentials. This leaks whether an email is
    registered, but the user is here on purpose to delete THEIR OWN
    account; a generic 200 would be hostile UX.
    """
    user = await _authenticate(db, payload.email, payload.password)
    if not user:
        raise HTTPException(
            status.HTTP_401_UNAUTHORIZED,
            "E-posta veya şifre hatalı.",
        )

    # Önce velinin eklediği çocuk profilleri (ayrı kullanıcı kayıtları),
    # sonra hesabın kendisi. Diğer tüm tablolar (profil, ilaçlar, ölçümler,
    # skorlar, eylem planı, egzersiz, rapor geçmişi…) veritabanında
    # ON DELETE CASCADE ile silinir; takip numarası eşleşmesi SET NULL olur.
    # Eskiden çocuk profilleri silinmeyip sahipsiz kalıyordu.
    from sqlalchemy import delete as sa_delete

    uid = user.id
    from app.services.uploads import purge_user_uploads
    child_ids = (await db.execute(select(User.id).where(User.parent_id == uid))).scalars().all()
    purge_user_uploads(uid, *child_ids)
    await db.execute(sa_delete(User).where(User.parent_id == uid))
    await db.execute(sa_delete(User).where(User.id == uid))
    await db.flush()

    return AccountDeletionImmediateResponse()
