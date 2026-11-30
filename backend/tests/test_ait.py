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
    s = ins.score("ait_global", {"benefit": 8, "burden": 2}, reverse_items={"burden"})
    assert s["total"] == 8.0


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
    assert "rqlq_s" in codes and not codes["rqlq_s"]["available"]
    assert "vqlq" not in codes  # venom tedavisi yok
    assert codes["ait_global"]["available"]
    r = await c.post("/api/v1/questionnaires/responses", json={"instrument": "rqlq_s", "answers": {"q1": 1}})
    assert r.status_code == 409
    r = await c.post("/api/v1/questionnaires/responses",
                     json={"instrument": "ait_global", "answers": {"benefit": 7, "burden": 3}})
    assert r.status_code == 201 and r.json()["scores"]["total"] == 7.0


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
