"""Resend mail client — sends doctor reports as PDF attachment."""
import base64
import html
import logging
import re
from dataclasses import dataclass
from datetime import date

import resend

from app.config import settings

log = logging.getLogger(__name__)


@dataclass
class SendResult:
    ok: bool
    message_id: str | None = None
    error: str | None = None


def _ensure_configured() -> bool:
    if not settings.resend_api_key:
        log.warning("RESEND_API_KEY not set — mail sending disabled")
        return False
    resend.api_key = settings.resend_api_key
    return True


def _safe_filename(name: str) -> str:
    tr = str.maketrans("çğıöşüÇĞİÖŞÜ", "cgiosuCGIOSU")
    s = re.sub(r"[^A-Za-z0-9]+", "_", name.translate(tr)).strip("_")
    return s or "hasta"


def send_doctor_report(
    to_email: str,
    patient_name: str,
    pdf_bytes: bytes,
    *,
    date_from: date,
    date_to: date,
    sections: list[str],
    doctor_name: str | None = None,
    note: str | None = None,
    reply_to: str | None = None,
) -> SendResult:
    """Blocking call — run it in a worker thread from async code."""
    if not _ensure_configured():
        return SendResult(False, error="mail_not_configured")

    period = f"{date_from:%d.%m.%Y} – {date_to:%d.%m.%Y}"
    hi = f"Sayın {html.escape(doctor_name)}," if doctor_name else "Sayın hekim,"
    hi_txt = f"Sayın {doctor_name}," if doctor_name else "Sayın hekim,"
    p = html.escape(patient_name)
    sec = ", ".join(sections)
    note_html = (
        f'<p style="background:#f3f7f7;border-left:3px solid #0f6e78;padding:8px 12px">'
        f"<b>Ailenin notu:</b><br>{html.escape(note).replace(chr(10), '<br>')}</p>"
        if note else ""
    )
    reply_line = (
        f"<p>Yanıtlamak için bu e-postayı doğrudan yanıtlayabilirsiniz "
        f"(yanıtınız {html.escape(reply_to)} adresine gider).</p>"
        if reply_to else ""
    )

    html_body = f"""
<div style="font-family:Arial,Helvetica,sans-serif;font-size:14px;color:#1f2433;line-height:1.5;max-width:560px">
  <p>{hi}</p>
  <p><b>{p}</b> için AiTakip uygulamasında tutulan alerjen immünoterapisi takip raporu ektedir (PDF).</p>
  <table style="font-size:13px;border-collapse:collapse;margin:8px 0">
    <tr><td style="color:#7a7f8e;padding:2px 12px 2px 0">Dönem</td><td>{period}</td></tr>
    <tr><td style="color:#7a7f8e;padding:2px 12px 2px 0">İçerik</td><td>{html.escape(sec)}</td></tr>
  </table>
  {note_html}
  {reply_line}
  <p>İyi çalışmalar,<br>AiTakip</p>
  <hr style="border:0;border-top:1px solid #e6e8ec">
  <small style="color:#7a7f8e">Bu e-posta, hasta/ailesinin isteğiyle AiTakip uygulamasından gönderilmiştir.
  Rapordaki veriler aile tarafından girilmiştir; klinik değerlendirmenin yerini tutmaz.</small>
</div>"""

    text_body = (
        f"{hi_txt}\n\n"
        f"{patient_name} için AiTakip uygulamasında tutulan alerjen immünoterapisi takip raporu ektedir (PDF).\n"
        f"Dönem: {period}\nİçerik: {sec}\n"
        + (f"\nAilenin notu:\n{note}\n" if note else "")
        + (f"\nYanıtlamak için bu e-postayı yanıtlayabilirsiniz ({reply_to}).\n" if reply_to else "")
        + "\nİyi çalışmalar,\nAiTakip\n\n"
        "Bu e-posta, hasta/ailesinin isteğiyle AiTakip uygulamasından gönderilmiştir.\n"
    )

    payload: dict = {
        "from": f"AiTakip <{settings.resend_from_email}>",
        "to": [to_email],
        "subject": f"AİT takip raporu — {patient_name} ({period})",
        "html": html_body,
        "text": text_body,
        "attachments": [{
            "filename": f"AiTakip_rapor_{_safe_filename(patient_name)}_{date_to:%Y%m%d}.pdf",
            "content": base64.b64encode(pdf_bytes).decode("ascii"),
        }],
    }
    if reply_to:
        payload["reply_to"] = reply_to

    try:
        res = resend.Emails.send(payload)
        mid = res.get("id") if isinstance(res, dict) else getattr(res, "id", None)
        return SendResult(True, message_id=mid)
    except Exception as e:  # noqa: BLE001
        log.error("Resend send failed: %s", e)
        return SendResult(False, error=f"resend: {str(e)[:300]}")
