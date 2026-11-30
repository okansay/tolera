"""Account deletion request emails — public-facing flow.

Two emails go out per request:
  1. Confirmation to the user who submitted the form (so they know we
     received it and don't double-submit).
  2. Notification to the admin (noreply@turkpediatri.com) so we actually act on
     it within the 30-day window promised in the privacy policy.

The endpoint always returns HTTP 200 regardless of whether the email
matches a real account — same rationale as forgot-password (prevents
account-existence enumeration).
"""
import logging

import resend

from app.config import settings

log = logging.getLogger(__name__)


def _ensure() -> bool:
    if not settings.resend_api_key:
        log.warning("RESEND_API_KEY missing — deletion-request mail skipped")
        return False
    resend.api_key = settings.resend_api_key
    return True


def send_account_deletion_confirmation(to_email: str, reason: str | None) -> bool:
    """Confirmation to the user — 'we got your request, here's what happens next'."""
    if not _ensure():
        return False

    reason_block = ""
    if reason:
        reason_block = f"""
            <p style="margin-top:16px;padding:12px;background:#F2F2F5;border-radius:8px;font-size:13px;color:#4A4F5E">
              <b>Belirttiğin gerekçe:</b><br/>{reason}
            </p>
        """

    html = f"""
        <div style="font-family:Arial,sans-serif;max-width:520px;margin:0 auto;color:#1F2433">
          <div style="background:#0B5FFF;color:#fff;padding:20px 24px;border-radius:16px 16px 0 0">
            <h1 style="margin:0;font-size:22px">AiTakip</h1>
          </div>
          <div style="background:#FAF8F5;padding:24px;border-radius:0 0 16px 16px;border:1px solid #EAEAEF;border-top:0">
            <p>Merhaba,</p>
            <p><b>Hesap silme talebini aldık.</b></p>
            <p>Verilerin <b>30 gün içinde</b> sunucularımızdan ve yedeklerden geri dönüşsüz olarak silinecektir. İşlem tamamlandığında bu e-posta adresine son bir bildirim göndereceğiz.</p>
            <p style="font-size:13px;color:#7A7F8E">Bu talebin sen tarafından yapılmadıysa hiçbir şey yapma — talep doğrulanmadan işlem başlatılmaz; eğer hesabını korumak istiyorsan <a href="mailto:noreply@turkpediatri.com">noreply@turkpediatri.com</a> adresine yaz.</p>
            {reason_block}
            <hr style="border:0;border-top:1px solid #EAEAEF;margin:24px 0"/>
            <p style="font-size:12px;color:#7A7F8E">Sorularınız için: <a href="mailto:noreply@turkpediatri.com">noreply@turkpediatri.com</a><br/>
              Gizlilik politikası: <a href="https://ait.turkpediatri.com/privacy.html">ait.turkpediatri.com/privacy.html</a></p>
          </div>
        </div>
    """
    text = (
        f"Merhaba,\n\n"
        f"Hesap silme talebini aldık. Verilerin 30 gün içinde sunucularımızdan "
        f"ve yedeklerden geri dönüşsüz olarak silinecektir.\n\n"
        f"{('Belirttiğin gerekçe: ' + reason + chr(10)) if reason else ''}\n"
        f"Sorularınız için: noreply@turkpediatri.com\n"
        f"Gizlilik politikası: https://ait.turkpediatri.com/privacy.html\n"
    )
    try:
        resend.Emails.send({
            "from": f"AiTakip <{settings.resend_from_email}>",
            "to": [to_email],
            "reply_to": settings.resend_from_email,
            "subject": "AiTakip — Hesap silme talebin alındı",
            "html": html,
            "text": text,
        })
        return True
    except Exception as e:  # noqa: BLE001
        log.error("Confirmation mail failed for %s: %s", to_email, e)
        return False


def send_account_deletion_admin_notice(
    user_email: str,
    reason: str | None,
    ip: str | None,
    user_agent: str | None,
) -> bool:
    """Admin notification — the team that actually processes the deletion.

    Sent to the same `resend_from_email` mailbox so all incoming admin
    notices land in one place. Contains the requester's email + raw
    metadata for fraud detection.
    """
    if not _ensure():
        return False

    rows = [
        ("Hesap e-posta", user_email),
        ("Gerekçe", reason or "—"),
        ("IP", ip or "—"),
        ("User agent", user_agent or "—"),
    ]
    rows_html = "".join(
        f"<tr><td style='padding:6px 12px;border:1px solid #ddd;font-weight:700'>{k}</td>"
        f"<td style='padding:6px 12px;border:1px solid #ddd;word-break:break-all'>{v}</td></tr>"
        for k, v in rows
    )
    html = f"""
        <div style="font-family:Arial,sans-serif;max-width:600px;color:#1F2433">
          <h2>Hesap silme talebi</h2>
          <table style="border-collapse:collapse;width:100%;font-size:14px">{rows_html}</table>
          <p style="margin-top:16px;color:#4A4F5E">30 gün içinde işlemi tamamla. Adımlar: <code>DELETE FROM users WHERE email = '{user_email}';</code> + ilgili tablolardaki cascading deletes + Redis cache flush.</p>
        </div>
    """
    text = (
        f"Hesap silme talebi\n\n"
        f"Hesap e-posta: {user_email}\n"
        f"Gerekçe: {reason or '—'}\n"
        f"IP: {ip or '—'}\n"
        f"User agent: {user_agent or '—'}\n\n"
        f"30 gün içinde işle.\n"
    )
    try:
        resend.Emails.send({
            "from": f"AiTakip deletion <{settings.resend_from_email}>",
            "to": [settings.resend_from_email],  # admin inbox
            "subject": f"[AiTakip] Hesap silme talebi — {user_email}",
            "html": html,
            "text": text,
        })
        return True
    except Exception as e:  # noqa: BLE001
        log.error("Admin notice failed for %s: %s", user_email, e)
        return False
