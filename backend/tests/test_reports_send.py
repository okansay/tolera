"""Hekime rapor: gerçek sonuç, profile kaydetme, hata yolları, sınır, paylaşım geçmişi."""
import pytest
from httpx import AsyncClient

from app.api.v1 import reports as rep
from app.services.mail_resend import SendResult

R = "/api/v1/reports"
BODY = {"date_from": "2026-09-14", "date_to": "2026-10-14", "include": ["courses", "diary", "medications"]}


@pytest.fixture
def sent(monkeypatch):
    calls: list = []

    def fake(to, name, pdf, **kw):
        calls.append({"to": to, "name": name, "pdf": pdf, **kw})
        return SendResult(True, message_id="msg_1")

    monkeypatch.setattr(rep, "send_doctor_report", fake)
    return calls


@pytest.mark.asyncio
async def test_send_needs_email_then_saves_to_profile(authed_client: AsyncClient, sent) -> None:
    r = await authed_client.post(f"{R}/send", json=BODY)
    assert r.status_code == 422 and "e-posta" in r.json()["detail"]

    await authed_client.put("/api/v1/diary/", json={"entry_date": "2026-10-01", "nasal_obstruction": 2,
        "rhinorrhea": 1, "sneezing": 1, "nasal_itching": 0, "ocular_itching": 0, "ocular_watering": 0,
        "meds_used": ["oral_ah"]})
    r = await authed_client.post(f"{R}/send", json={**BODY, "doctor_email": "Dr.Ali@Ornek.com",
                                                    "doctor_name": "Dr. Ali", "save_to_profile": True,
                                                    "note": "<b>gece</b> öksürüğü"})
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["status"] == "sent" and j["channel"] == "email" and "dr.ali@ornek.com" in j["message"]
    c = sent[0]
    assert c["to"] == "dr.ali@ornek.com" and c["pdf"][:4] == b"%PDF"
    assert c["reply_to"] == "ayse@test.com" and c["doctor_name"] == "Dr. Ali"
    assert c["sections"] == ["İmmünoterapi tedavileri", "Semptom-ilaç günlüğü (CSMS)", "Semptomatik ilaçlar"]
    prof = (await authed_client.get("/api/v1/profile/")).json()
    assert prof["doctor_email"] == "dr.ali@ornek.com" and prof["doctor_name"] == "Dr. Ali"

    # Kayıtlı adresle tekrar (alan boş)
    r = await authed_client.post(f"{R}/send", json=BODY)
    assert r.status_code == 200 and sent[1]["to"] == "dr.ali@ornek.com"


@pytest.mark.asyncio
async def test_send_failure_is_reported_and_logged(authed_client: AsyncClient, monkeypatch) -> None:
    monkeypatch.setattr(rep, "send_doctor_report", lambda *a, **k: SendResult(False, error="resend: boom"))
    r = await authed_client.post(f"{R}/send", json={**BODY, "doctor_email": "x@ornek.com"})
    assert r.status_code == 502 and "PDF" in r.json()["detail"]
    h = (await authed_client.get(f"{R}/history")).json()
    assert h[0]["status"] == "failed"


@pytest.mark.asyncio
async def test_validation_limit_and_share(authed_client: AsyncClient, sent, monkeypatch) -> None:
    bad = await authed_client.post(f"{R}/send", json={**BODY, "date_from": "2026-10-20", "doctor_email": "x@ornek.com"})
    assert bad.status_code == 422
    bad = await authed_client.post(f"{R}/send", json={**BODY, "include": [], "doctor_email": "x@ornek.com"})
    assert bad.status_code == 422
    bad = await authed_client.post(f"{R}/send", json={**BODY, "doctor_email": "gecersiz"})
    assert bad.status_code == 422

    monkeypatch.setattr(rep, "DAILY_EMAIL_LIMIT", 2)
    for _ in range(2):
        assert (await authed_client.post(f"{R}/send", json={**BODY, "doctor_email": "x@ornek.com"})).status_code == 200
    assert (await authed_client.post(f"{R}/send", json={**BODY, "doctor_email": "x@ornek.com"})).status_code == 429

    r = await authed_client.get(f"{R}/preview", params={"date_from": "2026-09-14", "date_to": "2026-10-14",
                                                         "include": ["reactions"], "share": "true"})
    assert r.status_code == 200 and r.content[:4] == b"%PDF"
    h = (await authed_client.get(f"{R}/history")).json()
    assert h[0]["channel"] == "share" and h[0]["status"] == "shared"
