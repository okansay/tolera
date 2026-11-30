"""Lightweight Accept-Language → tr|en resolver."""
from fastapi import Request


def language_from_request(request: Request, default: str = "tr") -> str:
    raw = request.headers.get("accept-language", default).lower()
    if raw.startswith("en"):
        return "en"
    return "tr"


MESSAGES: dict[str, dict[str, str]] = {
    "tr": {
        "email_taken": "Bu e-posta zaten kayıtlı",
        "invalid_credentials": "E-posta veya şifre hatalı",
        "account_disabled": "Hesap devre dışı",
        "session_expired": "Oturum süresi doldu — yeniden giriş yap",
        "doctor_email_missing": "Hekim e-postası tanımlı değil",
        "report_failed": "Rapor gönderilemedi",
    },
    "en": {
        "email_taken": "This email is already registered",
        "invalid_credentials": "Email or password is incorrect",
        "account_disabled": "Account disabled",
        "session_expired": "Session expired — please log in again",
        "doctor_email_missing": "Doctor email is not set",
        "report_failed": "Failed to send report",
    },
}


def t(lang: str, key: str) -> str:
    return MESSAGES.get(lang, MESSAGES["tr"]).get(key, key)
