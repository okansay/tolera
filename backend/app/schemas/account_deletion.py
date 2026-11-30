from pydantic import BaseModel

from app.schemas.common import NormEmail


class AccountDeletionRequest(BaseModel):
    email: NormEmail
    reason: str | None = None
    # Honeypot — bots fill any field that looks fillable; humans never
    # see this because the public form hides it with CSS. Non-empty
    # value silently drops the request (still returns 200).
    company: str | None = None


class AccountDeletionResponse(BaseModel):
    message: str = (
        "Talebin alındı. Eğer bu e-posta kayıtlıysa 30 gün içinde "
        "verilerin silinecek ve son bir bildirim göndereceğiz."
    )


class AccountDeletionImmediateRequest(BaseModel):
    """One-shot account-delete payload: prove identity with email +
    password, hit confirm, data is gone. Apple 5.1.1(v) wants the
    deletion reachable in a single flow with no manual processing."""

    email: NormEmail
    password: str


class AccountDeletionImmediateResponse(BaseModel):
    deleted: bool = True
    message: str = "Hesabınız ve tüm verileriniz silindi."
