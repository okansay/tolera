"""Hekime rapor: e-postayla gönderim, PDF önizleme/paylaşım ve geçmiş.

Gönderim artık istek içinde yapılır (PDF ~1 sn + Resend ~1 sn). Eskiden Celery
kuyruğuna atılıyordu; worker'da olay döngüsü hatası yüzünden kayıtlar "queued"
kalıyor, uygulama ise "gönderildi" gösteriyordu. Şimdi uygulama gerçek sonucu
alır: gönderildi ya da neden gönderilemediği.
"""
import asyncio
from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Query
from fastapi.responses import Response
from sqlalchemy import and_, desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.profile import Profile
from app.db.models.report_log import ReportLog
from app.db.models.user import User
from app.deps import get_current_user, get_subject
from app.schemas.reports import SECTIONS, ReportLogOut, SendReportRequest, SendReportResult
from app.services.mail_resend import send_doctor_report
from app.services.pdf_report import build_pdf_for_user

router = APIRouter()

DAILY_EMAIL_LIMIT = 10
MAX_RANGE_DAYS = 366
SECTION_LABELS = {
    "courses": "İmmünoterapi tedavileri", "adherence": "Doz uyumu",
    "diary": "Semptom-ilaç günlüğü (CSMS)", "reactions": "Yan etkiler",
    "questionnaires": "Ölçekler", "stings": "Arazi sokmaları",
    "medications": "Semptomatik ilaçlar",
}
DEFAULT_SECTIONS = list(SECTIONS)


def _check(date_from: date, date_to: date, include: list[str]) -> list[str]:
    if date_from > date_to:
        raise HTTPException(422, "Başlangıç tarihi bitişten sonra olamaz.")
    if (date_to - date_from).days > MAX_RANGE_DAYS:
        raise HTTPException(422, "Rapor aralığı en fazla 1 yıl olabilir.")
    inc = [s for s in SECTIONS if s in set(include)]
    if not inc:
        raise HTTPException(422, "Rapora en az bir bölüm ekleyin.")
    return inc


@router.post("/send", response_model=SendReportResult)
async def send_report(
    payload: SendReportRequest,
    current_user: User = Depends(get_current_user),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> dict:
    include = _check(payload.date_from, payload.date_to, payload.include)
    profile = (
        await db.execute(select(Profile).where(Profile.user_id == subject.id))
    ).scalar_one_or_none()
    if profile is None:
        raise HTTPException(404, "Profil bulunamadı.")

    to_email = str(payload.doctor_email) if payload.doctor_email else profile.doctor_email
    if not to_email:
        raise HTTPException(422, "Hekiminizin e-posta adresini girin.")
    doctor_name = (payload.doctor_name or "").strip() or None
    if not payload.doctor_email or to_email == profile.doctor_email:
        doctor_name = doctor_name or profile.doctor_name

    since = datetime.now(timezone.utc) - timedelta(days=1)
    sent_today = (await db.execute(
        select(func.count()).select_from(ReportLog).where(and_(
            ReportLog.user_id == current_user.id,
            ReportLog.channel == "email",
            ReportLog.status == "sent",
            ReportLog.sent_at >= since,
        ))
    )).scalar_one()
    if sent_today >= DAILY_EMAIL_LIMIT:
        raise HTTPException(429, "Bugün için gönderim sınırına ulaştınız. PDF'i paylaşarak iletebilirsiniz.")

    if payload.save_to_profile and payload.doctor_email:
        profile.doctor_email = to_email
        if payload.doctor_name is not None:
            profile.doctor_name = doctor_name

    log = ReportLog(
        user_id=current_user.id, doctor_email=to_email, date_from=payload.date_from,
        date_to=payload.date_to, included_data=include, status="sending", channel="email",
    )
    db.add(log)
    await db.flush()

    try:
        pdf = await build_pdf_for_user(db, subject.id, payload.date_from, payload.date_to, include)
    except Exception as e:  # noqa: BLE001
        log.status, log.error_message = "failed", f"pdf: {str(e)[:300]}"
        await db.commit()
        raise HTTPException(500, "Rapor oluşturulamadı. Lütfen tekrar deneyin.") from e

    note = (payload.note or "").strip() or None
    res = await asyncio.to_thread(
        send_doctor_report,
        to_email,
        f"{profile.first_name} {profile.last_name}".strip(),
        pdf,
        date_from=payload.date_from,
        date_to=payload.date_to,
        sections=[SECTION_LABELS[s] for s in include],
        doctor_name=doctor_name,
        note=note,
        reply_to=current_user.email,
    )
    log.status = "sent" if res.ok else "failed"
    log.message_id = res.message_id
    log.error_message = res.error
    await db.commit()
    if not res.ok:
        raise HTTPException(
            502, "E-posta şu an gönderilemedi. Biraz sonra tekrar deneyin ya da PDF'i paylaşın."
        )
    out = ReportLogOut.model_validate(log).model_dump()
    out["message"] = f"Rapor {to_email} adresine gönderildi."
    return out


@router.get("/preview")
async def preview_report(
    date_from: date,
    date_to: date,
    include: list[str] | None = Query(default=None),
    share: bool = False,
    current_user: User = Depends(get_current_user),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> Response:
    """PDF'i döndürür. share=true ise paylaşım geçmişe yazılır."""
    inc = _check(date_from, date_to, include or DEFAULT_SECTIONS)
    pdf = await build_pdf_for_user(db, subject.id, date_from, date_to, inc)
    if share:
        db.add(ReportLog(
            user_id=current_user.id, date_from=date_from, date_to=date_to,
            included_data=inc, status="shared", channel="share",
        ))
    return Response(
        content=pdf,
        media_type="application/pdf",
        headers={"Content-Disposition": f'inline; filename="AiTakip_rapor_{date_to:%Y%m%d}.pdf"'},
    )


@router.get("/history", response_model=list[ReportLogOut])
async def history(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[ReportLog]:
    result = await db.execute(
        select(ReportLog)
        .where(ReportLog.user_id == current_user.id)
        .order_by(desc(ReportLog.sent_at))
        .limit(20)
    )
    return list(result.scalars().all())


@router.get("/timeline")
async def timeline(
    months: int = Query(12, ge=1, le=60),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Birleşik zaman çizelgesi (AİT dozu, rinit/astım skorları, kurtarıcı, FEV1, FeNO, reaksiyonlar)."""
    from app.services.timeline import build_timeline

    d_to = date.today()
    idx = d_to.year * 12 + d_to.month - 1 - (months - 1)
    d_from = date(idx // 12, idx % 12 + 1, 1)
    return await build_timeline(db, subject.id, d_from, d_to)
