"""Sends password-reset emails via Resend.

Falls back gracefully when:
  - RESEND_API_KEY is empty (just logs)
  - Resend rejects (e.g. domain not yet verified): logs error, callers
    still see HTTP 200 so the API never reveals whether the email exists.
"""
import logging

import resend

from app.config import settings

log = logging.getLogger(__name__)


def _ensure() -> bool:
    if not settings.resend_api_key:
        log.warning("RESEND_API_KEY missing — password-reset email not sent")
        return False
    resend.api_key = settings.resend_api_key
    return True


def send_password_reset_email(to_email: str, first_name: str, token: str) -> bool:
    if not _ensure():
        return False

    reset_url = f"https://ait.turkpediatri.com/auth/reset-password?token={token}"
    html = f"""
        <div style="font-family:Arial,sans-serif;max-width:520px;margin:0 auto;color:#1F2433">
          <div style="background:#0B5FFF;color:#fff;padding:20px 24px;border-radius:16px 16px 0 0">
            <h1 style="margin:0;font-size:22px">AiTakip</h1>
          </div>
          <div style="background:#FAF8F5;padding:24px;border-radius:0 0 16px 16px;border:1px solid #EAEAEF;border-top:0">
            <p>Merhaba {first_name},</p>
            <p>Şifreni sıfırlamak için talepte bulundun. Aşağıdaki bağlantı <b>1 saat</b>
            geçerlidir, sadece bir kez kullanılabilir.</p>
            <p style="text-align:center;margin:24px 0">
              <a href="{reset_url}"
                 style="background:#0B5FFF;color:#fff;text-decoration:none;
                        padding:12px 24px;border-radius:12px;
                        display:inline-block;font-weight:700">
                Şifremi sıfırla
              </a>
            </p>
            <p style="font-size:13px;color:#7A7F8E">
              Bağlantı çalışmıyorsa adresi tarayıcına kopyala:<br/>
              <span style="word-break:break-all">{reset_url}</span>
            </p>
            <hr style="border:0;border-top:1px solid #EAEAEF;margin:24px 0"/>
            <p style="font-size:12px;color:#7A7F8E">
              Bu talebi sen yapmadıysan bu maili görmezden gel — şifrenin
              değişmesi için bağlantıya tıklaman gerek.
            </p>
          </div>
        </div>
    """
    # Plain-text fallback materially helps spam scoring — many filters dock
    # HTML-only mail. Mirror the link content so any client renders it.
    text = (
        f"Merhaba {first_name},\n\n"
        f"Şifreni sıfırlamak için talepte bulundun. Aşağıdaki bağlantı 1 saat "
        f"geçerlidir, sadece bir kez kullanılabilir:\n\n"
        f"{reset_url}\n\n"
        f"Bu talebi sen yapmadıysan bu maili görmezden gel — şifrenin "
        f"değişmesi için bağlantıya tıklaman gerek.\n\n"
        f"AiTakip"
    )
    try:
        resend.Emails.send({
            # Display name in the From line drops spam score noticeably and
            # gives the inbox a recognisable sender, not a bare address.
            "from": f"AiTakip <{settings.resend_from_email}>",
            "to": [to_email],
            "reply_to": settings.resend_from_email,
            "subject": "AiTakip — Şifre sıfırlama bağlantısı",
            "html": html,
            "text": text,
            "headers": {
                # Tells filters this is transactional/opt-out friendly.
                "List-Unsubscribe": f"<mailto:{settings.resend_from_email}?subject=unsubscribe>",
            },
        })
        log.info("password-reset mail sent to %s", to_email)
        return True
    except Exception as e:  # noqa: BLE001
        log.error("Resend send failed for %s: %s", to_email, e)
        return False
