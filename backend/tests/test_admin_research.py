"""Takip numaraları, panel girişi (e-posta + şifre), yetkiler, raporlar ve Excel."""
import io
import uuid

import pytest
from httpx import AsyncClient
from openpyxl import load_workbook

from app.core.security import hash_password
from app.core.study_codes import make_code, normalize
from app.db.base import AsyncSessionLocal
from app.db.models.admin import AdminUser

A = "/api/v1/admin"


def test_code_format_and_checksum() -> None:
    c = make_code("NFS", 12)
    assert normalize(c) == c
    assert normalize(c.lower().replace("-", " ")) == c
    assert normalize("NFS-021-" + c[-1]) is None  # yer değiştirme yakalanır
    assert normalize("çöp") is None
    assert normalize(c.replace("-", "\u2013")) == c  # uzun tire
    assert normalize(" " + c.lower().replace("-", "\u2011") + "\n") == c


async def _seed_admin(email: str, password: str, is_super: bool) -> None:
    async with AsyncSessionLocal() as db:
        db.add(AdminUser(email=email, full_name="Test", password_hash=hash_password(password),
                         is_super=is_super, must_change_password=False))
        await db.commit()


async def _login(client: AsyncClient, email: str, password: str) -> dict:
    r = await client.post(f"{A}/auth/login", json={"email": email, "password": password})
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["status"] == "ok" and j["token"]  # 2FA yok: e-posta + şifre yeterli
    return {"Authorization": f"Bearer {j['token']}"}


@pytest.mark.skip(reason="AİT hasta paneli uçları yeniden yazılıyor")
@pytest.mark.asyncio
async def test_full_research_flow(client: AsyncClient) -> None:
    await _seed_admin("super@ornek.com", "SuperSifre123", True)
    sup = await _login(client, "super@ornek.com", "SuperSifre123")

    # Hasta token'ı panelde geçmez
    pr = await client.post("/api/v1/auth/register", json={
        "email": "h1@ornek.com", "password": "Sifre1234", "first_name": "Ece", "last_name": "Kaya",
        "birth_date": "2016-05-01", "medical_disclaimer_accepted": True})
    pat_tok = {"Authorization": f"Bearer {pr.json()['access_token']}"}
    assert (await client.get(f"{A}/patients", headers=pat_tok)).status_code == 401
    assert (await client.get(f"{A}/patients")).status_code == 401

    # Çalışma + 3 numara
    st = (await client.post(f"{A}/studies", headers=sup, json={"prefix": "nfs", "name": "Ev egzersizi RKÇ"})).json()
    assert st["prefix"] == "NFS"
    codes = (await client.post(f"{A}/studies/{st['id']}/codes", headers=sup, json={"count": 3})).json()
    assert [c["code"] for c in codes] == [make_code("NFS", i) for i in (1, 2, 3)]
    dup = await client.post(f"{A}/studies", headers=sup, json={"prefix": "NFS", "name": "Başka"})
    assert dup.status_code == 409

    # Kayıtta takip no: geçersiz → 422 ve hesap açılmaz
    bad = await client.post("/api/v1/auth/register", json={
        "email": "h2@ornek.com", "password": "Sifre1234", "first_name": "Can", "last_name": "Ak",
        "birth_date": "2015-01-01", "study_code": "NFS-002-Q"})
    assert bad.status_code == 422
    ok = await client.post("/api/v1/auth/register", json={
        "email": "h2@ornek.com", "password": "Sifre1234", "first_name": "Can", "last_name": "Ak",
        "birth_date": "2015-01-01", "study_code": codes[1]["code"].lower()})
    assert ok.status_code == 201, ok.text
    h2 = {"Authorization": f"Bearer {ok.json()['access_token']}"}
    me = (await client.get("/api/v1/study/me", headers=h2)).json()
    assert me["enrolled"] and me["code"] == codes[1]["code"]

    # Kapalı çalışma: ayrı ve açık mesaj
    await client.patch(f"{A}/studies/{st['id']}", headers=sup, json={"is_active": False})
    r = await client.post("/api/v1/study/join", headers=pat_tok, json={"code": codes[0]["code"]})
    assert r.status_code == 422 and "katılım almıyor" in r.json()["detail"]
    await client.patch(f"{A}/studies/{st['id']}", headers=sup, json={"is_active": True})

    # Sonradan ekleme (Ayarlar), aynı numara başka hesaba verilemez
    r = await client.post("/api/v1/study/join", headers=pat_tok, json={"code": codes[0]["code"]})
    assert r.status_code == 200 and r.json()["enrolled"]
    r = await client.post("/api/v1/study/join", headers=h2, json={"code": codes[0]["code"]})
    assert r.status_code == 409
    # Ayrılma
    r = await client.post("/api/v1/study/leave", headers=h2)
    assert r.json()["enrolled"] is False and r.json()["withdrawn_at"]

    # Biraz veri
    m = (await client.post("/api/v1/medications/", headers=pat_tok, json={
        "name": "Flixotide", "type": "controller", "usage": "regular", "dose_count": 2,
        "frequency": "twice_daily", "times": ["08:00", "20:00"]})).json()
    await client.post(f"/api/v1/medications/{m['id']}/mark", headers=pat_tok,
                      json={"scheduled_time": "2026-10-14T05:00:00Z", "status": "taken"})
    await client.post("/api/v1/scores/act", headers=pat_tok, json={"q1": 5, "q2": 5, "q3": 4, "q4": 5, "q5": 4})

    # Hasta listesi ve filtre
    lst = (await client.get(f"{A}/patients", headers=sup)).json()["patients"]
    assert {p["last_name"] for p in lst} >= {"Kaya", "Ak"}
    only = (await client.get(f"{A}/patients", headers=sup, params={"study_id": st["id"]})).json()["patients"]
    assert {p["study_status"] for p in only} == {"Katılımcı", "Ayrıldı"}
    ece = next(p for p in lst if p["last_name"] == "Kaya")
    assert ece["study_code"] == codes[0]["code"]

    det = (await client.get(f"{A}/patients/{ece['user_id']}", headers=sup)).json()
    assert det["medications"][0]["name"] == "Flixotide" and det["study"]["code"] == codes[0]["code"]
    summ = (await client.get(f"{A}/reports/summary", headers=sup)).json()
    assert summ["patients"] >= 2 and summ["enrolled"] == 1 and summ["withdrawn"] == 1

    # Excel: tüm sayfalar, kimliksiz sürümde ad yok
    tok = sup["Authorization"].split()[1]
    x = await client.get(f"{A}/reports/export.xlsx", params={"t": tok, "study_id": st["id"]})
    assert x.status_code == 200, x.text
    wb = load_workbook(io.BytesIO(x.content))
    assert {"Özet", "Hastalar", "ACT-CACT", "İlaçlar", "İlaç kayıtları", "Eylem planı"} <= set(wb.sheetnames)
    assert "Ad Soyad" in [c.value for c in wb["Hastalar"][1]]
    x = await client.get(f"{A}/reports/export.xlsx", params={"t": tok, "identify": "false"})
    wb = load_workbook(io.BytesIO(x.content))
    heads = [c.value for c in wb["Hastalar"][1]]
    assert "Ad Soyad" not in heads and "E-posta" not in heads
    names = {str(c.value) for row in wb["Hastalar"].iter_rows() for c in row}
    assert "Kaya" not in " ".join(names)
    x = await client.get(f"{A}/studies/{st['id']}/codes.xlsx", params={"t": tok})
    assert x.status_code == 200
    pdf = await client.get(f"{A}/patients/{ece['user_id']}/report.pdf", params={"t": tok})
    assert pdf.status_code == 200 and pdf.content[:4] == b"%PDF"

    # Admin yönetimi: süper admin ekler; normal admin ekleyemez ama raporları kullanır
    r = await client.post(f"{A}/admins", headers=sup, json={"email": "dr@ornek.com", "full_name": "Dr Ali"})
    assert r.status_code == 201
    tmp = r.json()["temp_password"]
    adm_id = r.json()["admin"]["id"]
    adm = await _login(client, "dr@ornek.com", tmp)
    assert (await client.get(f"{A}/patients", headers=adm)).status_code == 403  # önce şifre değiştir
    r = await client.post(f"{A}/auth/change-password", headers=adm,
                          json={"current_password": tmp, "new_password": "YeniSifre12345"})
    assert r.status_code == 200
    assert (await client.get(f"{A}/patients", headers=adm)).status_code == 200
    assert (await client.post(f"{A}/studies/{st['id']}/codes", headers=adm, json={"count": 1})).status_code == 201
    assert (await client.post(f"{A}/admins", headers=adm,
                              json={"email": "x@ornek.com", "full_name": "X"})).status_code == 403
    assert (await client.delete(f"{A}/admins/{adm_id}", headers=adm)).status_code == 403
    me_id = (await client.get(f"{A}/auth/me", headers=sup)).json()["id"]
    assert (await client.delete(f"{A}/admins/{me_id}", headers=sup)).status_code == 400
    assert (await client.delete(f"{A}/admins/{adm_id}", headers=sup)).status_code == 204

    # Denetim kaydı
    au = (await client.get(f"{A}/audit", headers=sup)).json()
    acts = {a["action"] for a in au}
    assert {"login", "codes_generated", "view_patient", "export", "admin_created", "admin_deleted"} <= acts


@pytest.mark.asyncio
async def test_login_lockout(client: AsyncClient) -> None:
    await _seed_admin("kilit@ornek.com", "DogruSifre123", False)
    for _ in range(5):
        r = await client.post(f"{A}/auth/login", json={"email": "kilit@ornek.com", "password": "yanlis"})
        assert r.status_code == 401
    r = await client.post(f"{A}/auth/login", json={"email": "kilit@ornek.com", "password": "DogruSifre123"})
    assert r.status_code == 429
    _ = uuid.uuid4()


@pytest.mark.skip(reason="AİT hasta paneli uçları yeniden yazılıyor")
@pytest.mark.asyncio
async def test_detailed_report(client: AsyncClient) -> None:
    await _seed_admin("rap@ornek.com", "RaporSifre123", True)
    h = await _login(client, "rap@ornek.com", "RaporSifre123")
    pr = await client.post("/api/v1/auth/register", json={
        "email": "rh@ornek.com", "password": "Sifre1234", "first_name": "Ada", "last_name": "Ton",
        "birth_date": "2016-05-01", "medical_disclaimer_accepted": True})
    ph = {"Authorization": f"Bearer {pr.json()['access_token']}"}
    await client.post("/api/v1/scores/act", headers=ph, json={"q1": 4, "q2": 4, "q3": 4, "q4": 4, "q5": 4})
    await client.post("/api/v1/medications/", headers=ph, json={"name": "Flixotide", "type": "controller"})
    r = await client.get(f"{A}/reports/detailed", headers=h)
    assert r.status_code == 200, r.text
    p = next(x for x in r.json()["patients"] if x["last_name"] == "Ton")
    assert p["act_history"][0]["total"] == 20 and p["medications"][0]["name"] == "Flixotide"
    assert r.json()["summary"]["patients"] >= 1
