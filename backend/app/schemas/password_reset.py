from pydantic import BaseModel, Field

from app.schemas.common import NormEmail


class ForgotPasswordRequest(BaseModel):
    email: NormEmail


class ForgotPasswordResponse(BaseModel):
    """Always 200 — never reveal whether the email is registered."""
    message: str = (
        "Eğer bu e-posta kayıtlıysa, sıfırlama bağlantısı gönderildi. "
        "Gelen kutunu kontrol et."
    )


class ResetPasswordRequest(BaseModel):
    token: str = Field(min_length=20, max_length=64)
    new_password: str = Field(min_length=8, max_length=128)


class ResetPasswordResponse(BaseModel):
    message: str = "Şifren güncellendi. Yeni şifrenle giriş yapabilirsin."
