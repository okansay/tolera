"""AİT alanı: tedavi, doz, günlük (CSMS), reaksiyon dereceleri, anket, çocuk profili."""
from datetime import date, datetime, timedelta, timezone

import pytest
from httpx import AsyncClient

from app.core import ait_scoring as sc
from app.core import instruments as ins


def test_csms_eaaci() -> None:
    vals = dict.fromkeys(sc.SYMPTOM_FIELDS, 3)
    assert sc.csms(vals, ["incs", "oral_ah"]) == (3.0, 2, 5.0)
    vals["sneezing"] = None
    assert sc.csms(vals, ["ocs"]) == (None, 3, None)
    assert sc.daily_medication_score(["saba", "ics"]) == 0


def test_wao_2024_grades() -> None:
    assert sc.wao_systemic_grade(["nasal_symptoms"], 10) == (1, "1t")
    assert sc.wao_systemic_grade(["nasal_symptoms", "hives_limited"], 40) == (1, "1m")
    assert sc.wao_systemic_grade(["hives_limited"], 40) == (1, "1s")
    assert sc.wao_systemic_grade(["urticaria_widespread", "nausea"])[0] == 2
    assert sc.wao_systemic_grade(["wheeze_sob"])[0] == 3
    assert sc.wao_systemic_grade(["hypotension"])[0] == 4
    assert sc.wao_systemic_grade(["cardiac_arrest"])[0] == 5
    assert sc.wao_systemic_grade(["oral_itch"]) == (None, None)
    assert sc.urgency(3) == "emergency" and sc.urgency(2) == "action_plan" and sc.urgency(None) == "report"


def test_slit_local_grade_and_classification() -> None:
    assert sc.wao_slit_local_grade(troublesome=False, treated=False, discontinued=False) == 1
    assert sc.wao_slit_local_grade(troublesome=True, treated=False, discontinued=False) == 2
    assert sc.wao_slit_local_grade(troublesome=True, treated=True, discontinued=True) == 3
    assert sc.classify_reaction("scit", ["injection_swelling"], 120) == "large_local"
    assert sc.classify_reaction("scit", ["injection_swelling"], 40) == "local_scit"
    assert sc.classify_reaction("slit_drops", ["oral_itch"], None) == "local_slit"


def test_instrument_scoring() -> None:
    carat = {f"q{i}": 3 for i in range(1, 11)}
    s = ins.score("carat", carat)
    assert s["total"] == 30 and s["controlled"] and s["upper"] == 12
    carat["q1"] = carat["q2"] = carat["q3"] = 0
    s = ins.score("carat", carat)
    assert not s["upper_controlled"]
    assert ins.score("vqlq", {f"q{i}": 4 for i in range(1, 15)})["total"] == 4.0
    with pytest.raises(ins.ScoringError):
        ins.score("vqlq", {"q1": 8, **{f"q{i}": 4 for i in range(2, 15)}})
    with pytest.raises(ins.ScoringError):
        ins.score("vqlq", {"q1": 4})
    s = ins.score("ait_global", {"benefit": 8, "burden": 2})
    assert s["total"] == 8.0 and s["burden"] == 2


def test_new_instruments_scoring() -> None:
    g = ins.score("gina_control", {"day": 1, "night": 0, "reliever": 1, "activity": 0})
    assert g["level"] == "partly" and g["interpretation"] == "Kısmen kontrollü"
    assert ins.score("gina_control", {"day": 1, "night": 1, "reliever": 1, "activity": 0})["level"] == "uncontrolled"
    act = ins.score("act", {f"q{i}": 4 for i in range(1, 6)})
    assert act["total"] == 20 and act["interpretation"] == "Kontrol altında"
    assert ins.score("act", {f"q{i}": 3 for i in range(1, 6)})["interpretation"] == "Çok kötü kontrollü"
    p = ins.score("poem", {f"q{i}": 2 for i in range(1, 8)})
    assert p["total"] == 14 and p["interpretation"] == "Orta"
    assert ins.score("dlqi", {f"q{i}": 1 for i in range(1, 11)})["interpretation"] == "Orta etki"
    assert ins.score("aai_readiness", {"carry": 1, "two": 1, "expiry": 1, "practice": 0, "plan": 1})["total"] == 4


def test_schedule_rules() -> None:
    from datetime import timedelta
    from app.core.schedule import CourseInfo, build
    today = date(2026, 6, 1)
    start = today - timedelta(days=200)
    avail = set(ins.CATALOG)
    aero = [CourseInfo("aero", start, has_asthma=False)]
    sch = {x["code"]: x for x in build(aero, 30, {}, avail, today)}
    assert "act" not in sch and "vqlq" not in sch and sch["carat"]["status"] == "due"
    sch = {x["code"]: x for x in build([CourseInfo("aero", start, has_asthma=True)], 30,
                                        {"carat": today - timedelta(days=10)}, avail, today)}
    # ACT kullanılabiliyorsa GINA (yedek) takvimde yer almaz
    assert "act" in sch and "gina_control" not in sch
    sch2 = {x["code"] for x in build([CourseInfo("aero", start, has_asthma=True)], 30, {}, avail - {"act"}, today)}
    assert "gina_control" in sch2
    assert sch["carat"]["status"] == "upcoming" and sch["carat"]["next_due"] == today + timedelta(days=80)
    sch = {x["code"]: x for x in build([CourseInfo("aero", start)], 30,
                                        {"carat": today - timedelta(days=150)}, avail, today)}
    assert sch["carat"]["status"] == "overdue"
    venom = [CourseInfo("venom", today - timedelta(days=10))]
    sch = {x["code"]: x for x in build(venom, 40, {}, avail - {"vqlq"}, today)}
    assert sch["vqlq"]["status"] == "not_available" and sch["aai_readiness"]["status"] == "due"
    assert sch["espia"]["status"] == "upcoming"  # 90. günde başlar
    kid = {x["code"] for x in build(venom, 10, {}, avail, today)}
    assert "vqlq" not in kid and "aai_readiness" in kid


@pytest.mark.asyncio
async def test_course_dose_diary_flow(authed_client: AsyncClient) -> None:
    c = authed_client
    r = await c.post("/api/v1/courses/", json={
        "allergen_group": "aero", "allergens": ["d_pteronyssinus", "d_farinae"],
        "route": "slit_drops", "product_name": "Test SLIT", "start_date": str(date.today() - timedelta(days=9)),
    })
    assert r.status_code == 201, r.text
    course = r.json()
    assert course["planned_end_date"].startswith(str(date.today().year + 3)[:4])
    for i in range(5):
        t = (datetime.now(timezone.utc) - timedelta(days=i)).isoformat()
        assert (await c.post("/api/v1/doses/", json={"course_id": course["id"], "taken_at": t})).status_code == 201
    lst = (await c.get("/api/v1/courses/")).json()
    assert lst[0]["adherence_30d"] == 50.0

    bad = await c.post("/api/v1/courses/", json={"allergen_group": "venom", "allergens": ["vespula"],
                                                 "route": "slit_drops", "start_date": str(date.today())})
    assert bad.status_code == 422

    body = {"entry_date": str(date.today()), "nasal_obstruction": 3, "rhinorrhea": 3, "sneezing": 0,
            "nasal_itching": 0, "ocular_itching": 0, "ocular_watering": 0, "meds_used": ["incs"],
            "vas_global": 40}
    r = await c.put("/api/v1/diary/", json=body)
    assert r.status_code == 200 and r.json()["csms"] == 3.0 and r.json()["dms"] == 2
    r = await c.put("/api/v1/diary/", json={**body, "meds_used": []})  # aynı gün güncellenir
    assert r.json()["csms"] == 1.0
    summ = (await c.get("/api/v1/diary/summary?days=7")).json()
    assert summ["entries"] == 1 and summ["mean_csms"] == 1.0


@pytest.mark.asyncio
async def test_reactions_and_stings(authed_client: AsyncClient) -> None:
    c = authed_client
    course = (await c.post("/api/v1/courses/", json={
        "allergen_group": "venom", "allergens": ["apis_mellifera"], "route": "scit",
        "protocol": "cluster", "start_date": str(date.today()), "baseline_tryptase": 4.2,
        "index_reaction_grade": 3})).json()
    assert course["planned_end_date"].startswith(str(date.today().year + 5))
    now = datetime.now(timezone.utc).isoformat()
    r = await c.post("/api/v1/reactions/", json={
        "course_id": course["id"], "occurred_at": now, "onset_minutes": 10,
        "symptoms": ["urticaria_widespread", "wheeze_sob"], "treatments": ["adrenaline"]})
    assert r.status_code == 201, r.text
    j = r.json()
    assert j["category"] == "systemic" and j["wao_systemic_grade"] == 3 and j["urgency"] == "emergency"
    r = await c.post("/api/v1/reactions/", json={
        "course_id": course["id"], "occurred_at": now, "symptoms": ["injection_swelling"],
        "local_size_mm": 130, "duration_hours": 30})
    assert r.json()["category"] == "large_local" and r.json()["urgency"] == "report"

    r = await c.post("/api/v1/stings/", json={"course_id": course["id"], "occurred_at": now,
                                              "insect": "honeybee", "reaction": "local",
                                              "symptoms": ["hives_limited"]})
    assert r.status_code == 201 and r.json()["reaction"] == "systemic" and r.json()["wao_systemic_grade"] == 1


@pytest.mark.asyncio
async def test_questionnaire_gating_and_builtin(authed_client: AsyncClient) -> None:
    c = authed_client
    await c.post("/api/v1/courses/", json={"allergen_group": "aero", "allergens": ["grass_pollen"],
                                           "route": "slit_tablet", "start_date": str(date.today())})
    cat = (await c.get("/api/v1/questionnaires/catalog")).json()
    codes = {i["code"]: i for i in cat}
    assert "mini_rqlq" in codes and not codes["mini_rqlq"]["available"]
    assert "vqlq" not in codes  # venom tedavisi yok
    assert codes["ait_global"]["available"]
    r = await c.post("/api/v1/questionnaires/responses", json={"instrument": "mini_rqlq", "answers": {"q1": 1}})
    assert r.status_code == 409
    r = await c.post("/api/v1/questionnaires/responses",
                     json={"instrument": "ait_global", "answers": {"benefit": 7, "burden": 3}})
    assert r.status_code == 201 and r.json()["scores"]["total"] == 7.0
    sch = {x["code"]: x for x in (await c.get("/api/v1/questionnaires/schedule")).json()}
    assert sch["ait_global"]["status"] == "upcoming"      # az önce dolduruldu
    assert sch["mini_rqlq"]["status"] == "not_available"
    assert "act" not in sch
    r = await c.post("/api/v1/questionnaires/responses",
                     json={"instrument": "gina_control", "answers": {"day": 0, "night": 0, "reliever": 0, "activity": 0}})
    assert r.status_code == 201 and r.json()["scores"]["interpretation"] == "İyi kontrollü"
    s = (await c.get("/api/v1/diary/summary?days=7")).json()
    assert "well_days" in s and "mean_tnss" in s


@pytest.mark.asyncio
async def test_parent_acts_for_child(client: AsyncClient) -> None:
    r = await client.post("/api/v1/auth/register", json={
        "email": "anne@ornek.com", "password": "Sifre1234", "first_name": "Zeynep", "last_name": "Ak",
        "birth_date": "1988-01-01", "role": "parent"})
    assert r.status_code == 201, r.text
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    child = (await client.post("/api/v1/profile/children/", headers=h, json={
        "first_name": "Can", "last_name": "Ak", "birth_date": "2017-06-01"})).json()
    hc = {**h, "X-Subject-Id": child["user_id"]}
    r = await client.post("/api/v1/courses/", headers=hc, json={
        "allergen_group": "aero", "allergens": ["cat"], "route": "scit", "start_date": str(date.today())})
    assert r.status_code == 201
    assert len((await client.get("/api/v1/courses/", headers=hc)).json()) == 1
    assert len((await client.get("/api/v1/courses/", headers=h)).json()) == 0
    cat = (await client.get("/api/v1/questionnaires/catalog", headers=hc)).json()
    assert {"caratkids", "prqlq"} <= {i["code"] for i in cat}
    other = {**h, "X-Subject-Id": "00000000-0000-0000-0000-000000000000"}
    assert (await client.get("/api/v1/courses/", headers=other)).status_code == 404


@pytest.mark.asyncio
async def test_questionnaire_push_reminders(authed_client: AsyncClient, monkeypatch) -> None:
    from datetime import timedelta
    from app.tasks import reminders as rem
    c = authed_client
    start = date.today() - timedelta(days=30)
    await c.post("/api/v1/courses/", json={"allergen_group": "venom", "allergens": ["apis_mellifera"],
                                           "route": "scit", "start_date": str(start)})
    r = await c.post("/api/v1/notifications/token", json={"token": "token-abcdef-123", "platform": "android"})
    assert r.status_code == 204, r.text
    sent: list = []
    monkeypatch.setattr(rem, "send_to_user_tokens", lambda t, title, body, data=None: sent.append(body) or len(t))
    today = date.today()
    assert (await rem._questionnaire_reminders(today))["notified"] == 1
    assert "Acil hazırlık" in sent[0]
    assert (await rem._questionnaire_reminders(today))["notified"] == 0           # aynı gün tekrar yok
    assert (await rem._questionnaire_reminders(today + timedelta(days=2)))["notified"] == 0
    assert (await rem._questionnaire_reminders(today + timedelta(days=3)))["notified"] == 1
    r = await c.post("/api/v1/questionnaires/responses", json={
        "instrument": "aai_readiness", "answers": {"carry": 1, "two": 1, "expiry": 1, "practice": 1, "plan": 1}})
    assert r.status_code == 201
    assert (await rem._questionnaire_reminders(today + timedelta(days=10)))["notified"] == 0


@pytest.mark.asyncio
async def test_clinical_profile_and_course_summary(authed_client: AsyncClient) -> None:
    from datetime import datetime, timedelta, timezone
    c = authed_client
    r = await c.put("/api/v1/clinical/", json={"diagnoses": ["asthma", "allergic_rhinitis", "asthma"],
                                               "weight_kg": 70, "height_cm": 175})
    assert r.status_code == 200, r.text
    j = r.json()
    assert j["diagnoses"] == ["allergic_rhinitis", "asthma"] and j["bmi"] == 22.9 and j["anthropometry_date"]
    # Astım tanısı → astım ölçekleri takvime girer (tedavide işaret olmasa da)
    start = date.today() - timedelta(days=60)
    slit = (await c.post("/api/v1/courses/", json={
        "allergen_group": "aero", "allergens": ["grass_pollen"], "route": "slit_tablet",
        "start_date": str(start), "first_dose_date": str(start), "maintenance_dose": "1 tablet",
        "phase": "initiation"})).json()
    assert slit["phase"] == "initiation" and slit["first_dose_date"] == str(start)
    sch = {x["code"] for x in (await c.get("/api/v1/questionnaires/schedule")).json()}
    assert "gina_control" in sch
    now = datetime.now(timezone.utc)
    for i in range(3):
        await c.post("/api/v1/doses/", json={"course_id": slit["id"], "taken_at": (now - timedelta(days=i)).isoformat()})
    r = await c.post("/api/v1/doses/", json={"course_id": slit["id"], "status": "missed",
                                             "skip_reason": "forgot", "scheduled_at": (now - timedelta(days=4)).isoformat()})
    assert r.status_code == 201, r.text
    await c.post("/api/v1/reactions/", json={"course_id": slit["id"], "occurred_at": now.isoformat(),
                                             "symptoms": ["oral_itch", "nausea_local"]})
    await c.post("/api/v1/questionnaires/responses",
                 json={"instrument": "gina_control", "answers": {"day": 1, "night": 0, "reliever": 0, "activity": 0}})
    scit = (await c.post("/api/v1/courses/", json={
        "allergen_group": "aero", "allergens": ["d_pteronyssinus"], "route": "scit", "phase": "maintenance",
        "start_date": str(start), "maintenance_interval_days": 28})).json()
    for days, site in ((70, "left_arm"), (42, "right_arm"), (0, "left_arm")):
        await c.post("/api/v1/doses/", json={"course_id": scit["id"], "site": site,
                                             "taken_at": (now - timedelta(days=days)).isoformat()})
    cs = {x["route"]: x for x in (await c.get("/api/v1/courses/")).json()}
    s, i = cs["slit_tablet"], cs["scit"]
    assert s["doses_taken_30d"] == 3 and s["doses_missed_30d"] == 1 and s["skip_reasons_30d"] == {"forgot": 1}
    assert s["reaction_counts"]["oral_local"] == 1 and s["reaction_counts"]["gi_local"] == 1
    assert s["usual_time"] and s["adherence_30d"] is not None and s["last_reaction"]["category"] == "local_slit"
    assert s["asthma_control"]["interpretation"] == "Kısmen kontrollü"
    assert i["last_site"] == "left_arm" and i["suggested_site"] == "right_arm"
    assert i["on_time_pct"] == 50.0 and i["late_injections_12m"] == 1   # 28 gün ✓, 42 gün geç
    assert i["next_dose_due"] is not None


@pytest.mark.asyncio
async def test_slit_adherence_ad_instruments_photos_measurements(authed_client: AsyncClient, tmp_path, monkeypatch) -> None:
    from app.config import settings
    monkeypatch.setattr(settings, "upload_dir", str(tmp_path))
    c = authed_client
    slit = (await c.post("/api/v1/courses/", json={"allergen_group": "aero", "allergens": ["cat"],
                                                   "route": "slit_drops", "start_date": str(date.today())})).json()
    cat = {i["code"] for i in (await c.get("/api/v1/questionnaires/catalog")).json()}
    assert "slit_adherence" in cat and "poem" not in cat
    await c.put("/api/v1/clinical/", json={"diagnoses": ["atopic_dermatitis"]})
    cat = {i["code"] for i in (await c.get("/api/v1/questionnaires/catalog")).json()}
    assert {"poem", "dlqi"} <= cat and "cdlqi" not in cat
    det = (await c.get("/api/v1/questionnaires/catalog/slit_adherence")).json()
    assert det["items"][1]["options"][0]["value"] == "forgot"
    r = await c.post("/api/v1/questionnaires/responses", json={
        "instrument": "slit_adherence", "course_id": slit["id"],
        "answers": {"missed": 2, "reasons": ["forgot", "child_refused", "bogus"]}})
    assert r.status_code == 201, r.text
    sc_ = r.json()["scores"]
    assert sc_["total"] == 71.4 and sc_["reasons"] == ["forgot", "child_refused"] and "hekiminle" in sc_["interpretation"]
    course = (await c.get("/api/v1/courses/")).json()[0]
    assert course["self_reported_adherence_4w"] == 71.4 and course["self_reported_reasons"]["forgot"] == 1
    # Lokal reaksiyon boyut sınıfı + fotoğraf
    rx = (await c.post("/api/v1/reactions/", json={
        "course_id": slit["id"], "occurred_at": "2026-11-30T10:00:00+03:00", "local_size_class": "gt_10",
        "symptoms": ["injection_redness", "injection_swelling"], "onset_minutes": 30, "duration_hours": 30})).json()
    assert rx["category"] == "large_local" and rx["local_size_class"] == "gt_10"
    png = b"\x89PNG\r\n\x1a\n" + b"0" * 100
    r = await c.post(f"/api/v1/reactions/{rx['id']}/photos", files={"file": ("a.png", png, "image/png")})
    assert r.status_code == 201, r.text
    pid = r.json()["id"]
    r = await c.post(f"/api/v1/reactions/{rx['id']}/photos", files={"file": ("a.txt", b"x", "text/plain")})
    assert r.status_code == 415
    assert (await c.get(f"/api/v1/reactions/photos/{pid}")).content == png
    assert len((await c.get(f"/api/v1/reactions/{rx['id']}/photos")).json()) == 1
    assert (await c.delete(f"/api/v1/reactions/photos/{pid}")).status_code == 204
    # Ölçümler
    r = await c.post("/api/v1/measurements/", json={"measured_on": str(date.today()), "kind": "feno", "value": 32})
    assert r.status_code == 201 and r.json()["source"] == "patient"
    assert len((await c.get("/api/v1/measurements/?kind=feno")).json()) == 1
    # Günlükte yeni alanlar
    r = await c.put("/api/v1/diary/", json={"entry_date": str(date.today()), "reliever_puffs": 4, "itch_nrs": 6, "sleep_loss_nrs": 3})
    assert r.status_code in (200, 201), r.text
    ref = (await c.get("/api/v1/reference/")).json()
    assert ref["skip_reasons"][0]["code"] == "forgot" and ref["measurement_kinds"]


@pytest.mark.asyncio
async def test_timeline_and_full_pdf(authed_client: AsyncClient) -> None:
    from datetime import datetime, timedelta, timezone
    c = authed_client
    await c.put("/api/v1/clinical/", json={"diagnoses": ["asthma"], "weight_kg": 30, "height_cm": 130})
    co = (await c.post("/api/v1/courses/", json={"allergen_group": "aero", "allergens": ["cat"], "route": "scit",
                                                 "phase": "maintenance", "maintenance_interval_days": 28,
                                                 "start_date": str(date.today() - timedelta(days=90))})).json()
    now = datetime.now(timezone.utc)
    await c.post("/api/v1/doses/", json={"course_id": co["id"], "taken_at": now.isoformat(), "site": "left_arm"})
    await c.put("/api/v1/diary/", json={"entry_date": str(date.today()), "nasal_obstruction": 2, "rhinorrhea": 1,
                                        "sneezing": 1, "nasal_itching": 0, "ocular_itching": 0, "ocular_watering": 0,
                                        "meds_used": ["incs"], "reliever_puffs": 2})
    await c.post("/api/v1/measurements/", json={"measured_on": str(date.today()), "kind": "fev1_pct", "value": 88})
    await c.post("/api/v1/questionnaires/responses",
                 json={"instrument": "gina_control", "answers": {"day": 0, "night": 0, "reliever": 0, "activity": 0}})
    tl = (await c.get("/api/v1/reports/timeline?months=3")).json()
    cur = tl["monthly"][-1]
    assert len(tl["months"]) == 3 and cur["doses"] == 1 and cur["tnss"] == 4 and cur["reliever_puffs"] == 2
    assert cur["fev1_pct"] == 88 and cur["asthma_control"]["instrument"] == "gina_control"
    r = await c.get("/api/v1/reports/preview", params={"date_from": str(date.today() - timedelta(days=60)),
                                                        "date_to": str(date.today())})
    assert r.status_code == 200 and r.content[:4] == b"%PDF", r.text[:300]
    import os
    if os.environ.get("SAVE_PDF"):
        open(os.environ["SAVE_PDF"], "wb").write(r.content)


@pytest.mark.asyncio
async def test_treatment_pause(authed_client: AsyncClient) -> None:
    from datetime import datetime, timedelta, timezone
    c = authed_client
    today = date.today()
    co = (await c.post("/api/v1/courses/", json={"allergen_group": "aero", "allergens": ["cat"], "route": "slit_drops",
                                                 "start_date": str(today - timedelta(days=29))})).json()
    now = datetime.now(timezone.utc)
    for i in range(10, 20):   # 10 gün doz
        await c.post("/api/v1/doses/", json={"course_id": co["id"], "taken_at": (now - timedelta(days=i)).isoformat()})
    r = await c.post(f"/api/v1/courses/{co['id']}/pauses", json={
        "start_date": str(today - timedelta(days=9)), "reason": "illness", "decided_by": "doctor"})
    assert r.status_code == 201, r.text
    pid = r.json()["id"]
    assert (await c.post(f"/api/v1/courses/{co['id']}/pauses", json={
        "start_date": str(today), "reason": "travel"})).status_code == 409
    cv = (await c.get("/api/v1/courses/")).json()[0]
    assert cv["active_pause"]["reason"] == "illness" and cv["paused_days_90d"] == 10
    # 30 günün 10'u ara → payda 20; 10 doz → %50 (ara olmasa %33)
    assert cv["adherence_30d"] == 50.0
    r = await c.patch(f"/api/v1/courses/pauses/{pid}/end", json={"end_date": str(today), "resume_note": "aynı dozdan"})
    assert r.status_code == 200 and r.json()["end_date"] == str(today)
    cv = (await c.get("/api/v1/courses/")).json()[0]
    assert cv["active_pause"] is None or cv["active_pause"]["reason"] == "illness"   # bugün bitti → bugün dahil
    assert len(cv["pauses"]) == 1 and cv["pauses"][0]["resume_note"] == "aynı dozdan"
    ref = (await c.get("/api/v1/reference/")).json()
    assert any(x["code"] == "pregnancy" for x in ref["pause_reasons"])
    assert (await c.delete(f"/api/v1/courses/pauses/{pid}")).status_code == 204


@pytest.mark.asyncio
async def test_demo_login_and_delete_me(client: AsyncClient) -> None:
    r = await client.post("/api/v1/auth/demo")
    assert r.status_code == 200, r.text
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    courses = (await client.get("/api/v1/courses/", headers=h)).json()
    assert len(courses) == 2 and any(c["route"] == "scit" for c in courses)
    assert len((await client.get("/api/v1/diary/?days=30", headers=h)).json()) > 10
    assert (await client.get("/api/v1/reports/timeline?months=6", headers=h)).status_code == 200
    # ikinci demo girişi aynı hesabı verir
    r2 = await client.post("/api/v1/auth/demo")
    h2 = {"Authorization": f"Bearer {r2.json()['access_token']}"}
    assert (await client.get("/api/v1/courses/", headers=h2)).json()[0]["id"] in {c["id"] for c in courses}
    from app.tasks.reminders import _reset_demo
    assert (await _reset_demo())["ok"]
    # uygulama içi hesap silme
    reg = await client.post("/api/v1/auth/register", json={
        "email": "sil@ornek.com", "password": "Sifre1234", "first_name": "A", "last_name": "B",
        "birth_date": "1990-01-01", "role": "patient"})
    hh = {"Authorization": f"Bearer {reg.json()['access_token']}"}
    assert (await client.delete("/api/v1/auth/me", headers=hh)).status_code == 204
    assert (await client.post("/api/v1/auth/login", json={"email": "sil@ornek.com", "password": "Sifre1234"})).status_code == 401
