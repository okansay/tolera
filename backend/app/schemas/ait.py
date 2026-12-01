import uuid
from datetime import date, datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, Field, field_validator

from app.core.ait_scoring import ALL_MED_CODES, LOCAL_CODES, SYMPTOM_CODES

AllergenGroup = Literal["aero", "venom"]
Route = Literal["scit", "slit_drops", "slit_tablet"]
Protocol = Literal[
    "conventional", "cluster", "rush", "ultra_rush", "preseasonal", "coseasonal", "perennial"
]
Phase = Literal["initiation", "buildup", "maintenance", "completed", "stopped"]
SkipReason = Literal["forgot", "side_effect", "travel", "ran_out", "child_refused", "family_refused", "financial",
                     "illness", "asthma_flare", "oral_lesion", "doctor_advice", "no_benefit", "taste_inconvenient", "other"]
LocalSize = Literal["none", "lt_2_5", "2_5_to_10", "gt_10"]

AERO_ALLERGENS = {
    "d_pteronyssinus", "d_farinae", "grass_pollen", "tree_pollen", "olive", "birch",
    "cypress", "weed_pollen", "parietaria", "ragweed", "mugwort", "alternaria",
    "cat", "dog", "cockroach", "other",
}
VENOM_ALLERGENS = {"apis_mellifera", "vespula", "polistes", "vespa", "other"}


# ─── Tedavi ───────────────────────────────────────────────────────────

class CourseBase(BaseModel):
    allergen_group: AllergenGroup
    allergens: list[str] = Field(default_factory=list, max_length=12)
    route: Route
    product_name: str | None = Field(default=None, max_length=200)
    manufacturer: str | None = Field(default=None, max_length=120)
    protocol: Protocol | None = None
    phase: Phase = "buildup"
    start_date: date
    first_dose_date: date | None = None
    maintenance_start_date: date | None = None
    planned_end_date: date | None = None
    maintenance_interval_days: int | None = Field(default=None, ge=1, le=120)
    maintenance_dose: str | None = Field(default=None, max_length=60)
    daily_time: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")
    prescriber_name: str | None = Field(default=None, max_length=200)
    clinic: str | None = Field(default=None, max_length=200)
    baseline_tryptase: float | None = Field(default=None, ge=0, le=500)
    has_autoinjector: bool | None = None
    has_asthma: bool | None = None
    autoinjector_expiry: date | None = None
    index_reaction_grade: int | None = Field(default=None, ge=1, le=5)
    notes: str | None = Field(default=None, max_length=2000)


class CourseCreate(CourseBase):
    @field_validator("allergens")
    @classmethod
    def _codes(cls, v: list[str], info) -> list[str]:
        allowed = AERO_ALLERGENS | VENOM_ALLERGENS
        bad = [a for a in v if a not in allowed]
        if bad:
            raise ValueError(f"Bilinmeyen alerjen kodu: {', '.join(bad)}")
        return v


class CourseUpdate(BaseModel):
    allergens: list[str] | None = None
    product_name: str | None = Field(default=None, max_length=200)
    manufacturer: str | None = Field(default=None, max_length=120)
    protocol: Protocol | None = None
    phase: Phase | None = None
    maintenance_start_date: date | None = None
    first_dose_date: date | None = None
    planned_end_date: date | None = None
    end_date: date | None = None
    stop_reason: str | None = Field(default=None, max_length=200)
    maintenance_interval_days: int | None = Field(default=None, ge=1, le=120)
    maintenance_dose: str | None = Field(default=None, max_length=60)
    daily_time: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")
    prescriber_name: str | None = Field(default=None, max_length=200)
    clinic: str | None = Field(default=None, max_length=200)
    baseline_tryptase: float | None = Field(default=None, ge=0, le=500)
    has_autoinjector: bool | None = None
    has_asthma: bool | None = None
    autoinjector_expiry: date | None = None
    index_reaction_grade: int | None = Field(default=None, ge=1, le=5)
    notes: str | None = Field(default=None, max_length=2000)
    is_active: bool | None = None


class CourseOut(CourseBase):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    end_date: date | None = None
    stop_reason: str | None = None
    is_active: bool
    created_at: datetime
    # Hesaplanan
    next_dose_due: datetime | None = None
    days_on_treatment: int | None = None
    adherence_30d: float | None = None
    adherence_90d: float | None = None
    last_dose_at: datetime | None = None
    last_dose_amount: str | None = None
    last_site: str | None = None
    suggested_site: str | None = None
    doses_taken_30d: int = 0
    doses_missed_30d: int = 0           # "almadım" olarak kaydedilen
    days_unrecorded_30d: int | None = None   # SLIT: hiç kayıt girilmeyen gün
    skip_reasons_30d: dict[str, int] = {}
    usual_time: str | None = None       # SLIT: son 30 günde doz saatinin ortancası
    self_reported_adherence_4w: float | None = None   # SLIT haftalık öz bildirim ortalaması (son 4)
    self_reported_reasons: dict[str, int] = {}
    on_time_pct: float | None = None    # SCIT: son 12 ayda planlanan aralık +7 gün içinde yapılan enjeksiyonlar
    late_injections_12m: int | None = None
    reaction_counts: dict[str, int] = {}
    last_reaction: dict | None = None
    asthma_control: dict | None = None
    active_pause: dict | None = None
    pauses: list[dict] = []
    paused_days_90d: int = 0


# ─── Doz ──────────────────────────────────────────────────────────────

class DoseCreate(BaseModel):
    course_id: uuid.UUID
    taken_at: datetime | None = None
    scheduled_at: datetime | None = None
    status: Literal["planned", "taken", "missed", "postponed"] = "taken"
    dose_amount: str | None = Field(default=None, max_length=40)
    dose_unit: str | None = Field(default=None, max_length=20)
    vial: str | None = Field(default=None, max_length=60)
    site: Literal["left_arm", "right_arm", "sublingual"] | None = None
    administered_at_place: Literal["clinic", "home"] | None = None
    skip_reason: SkipReason | None = None
    observation_minutes: int | None = Field(default=None, ge=0, le=240)
    precheck: dict[str, bool] | None = None
    notes: str | None = Field(default=None, max_length=1000)


class DoseOut(DoseCreate):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    created_at: datetime


# ─── Reaksiyon ────────────────────────────────────────────────────────

class ReactionCreate(BaseModel):
    course_id: uuid.UUID | None = None
    dose_id: uuid.UUID | None = None
    occurred_at: datetime
    onset_minutes: int | None = Field(default=None, ge=0, le=10080)
    symptoms: list[str] = Field(default_factory=list, max_length=40)
    local_size_mm: int | None = Field(default=None, ge=0, le=1000)
    local_size_class: LocalSize | None = None
    duration_hours: float | None = Field(default=None, ge=0, le=720)
    troublesome: bool = False
    treatments: list[
        Literal["none", "antihistamine", "steroid", "bronchodilator", "adrenaline",
                "emergency_visit", "hospitalized", "ice_local"]
    ] = Field(default_factory=list)
    led_to_discontinuation: bool = False
    notes: str | None = Field(default=None, max_length=2000)

    @field_validator("symptoms")
    @classmethod
    def _known(cls, v: list[str]) -> list[str]:
        bad = [s for s in v if s not in SYMPTOM_CODES and s not in LOCAL_CODES]
        if bad:
            raise ValueError(f"Bilinmeyen belirti kodu: {', '.join(bad)}")
        return v


class ReactionOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    course_id: uuid.UUID | None
    dose_id: uuid.UUID | None
    occurred_at: datetime
    onset_minutes: int | None
    category: str
    symptoms: list[str]
    local_size_mm: int | None
    local_size_class: str | None = None
    duration_hours: float | None
    treatments: list[str]
    led_to_discontinuation: bool
    wao_slit_grade: int | None
    wao_systemic_grade: int | None
    grade_confirmed_by_doctor: bool
    notes: str | None
    created_at: datetime
    urgency: str | None = None
    grade1_subtype: str | None = None


# ─── Günlük ───────────────────────────────────────────────────────────

Score03 = int | None


class DiaryUpsert(BaseModel):
    entry_date: date
    nasal_obstruction: Score03 = Field(default=None, ge=0, le=3)
    rhinorrhea: Score03 = Field(default=None, ge=0, le=3)
    sneezing: Score03 = Field(default=None, ge=0, le=3)
    nasal_itching: Score03 = Field(default=None, ge=0, le=3)
    ocular_itching: Score03 = Field(default=None, ge=0, le=3)
    ocular_watering: Score03 = Field(default=None, ge=0, le=3)
    asthma_symptoms: Score03 = Field(default=None, ge=0, le=3)
    reliever_puffs: int | None = Field(default=None, ge=0, le=60)
    itch_nrs: int | None = Field(default=None, ge=0, le=10)
    sleep_loss_nrs: int | None = Field(default=None, ge=0, le=10)
    night_awakening: bool | None = None
    meds_used: list[str] = Field(default_factory=list, max_length=20)
    vas_global: int | None = Field(default=None, ge=0, le=100)
    vas_nose: int | None = Field(default=None, ge=0, le=100)
    vas_eyes: int | None = Field(default=None, ge=0, le=100)
    vas_asthma: int | None = Field(default=None, ge=0, le=100)
    vas_work: int | None = Field(default=None, ge=0, le=100)
    notes: str | None = Field(default=None, max_length=1000)

    @field_validator("meds_used")
    @classmethod
    def _meds(cls, v: list[str]) -> list[str]:
        bad = [m for m in v if m not in ALL_MED_CODES]
        if bad:
            raise ValueError(f"Bilinmeyen ilaç kodu: {', '.join(bad)}")
        return sorted(set(v))


class DiaryOut(DiaryUpsert):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    dss: float | None
    dms: int | None
    csms: float | None


class DiarySummary(BaseModel):
    days: int
    entries: int
    mean_dss: float | None
    mean_dms: float | None
    mean_csms: float | None
    mean_vas_global: float | None
    symptom_free_days: int
    rescue_free_days: int
    mean_tnss: float | None = None
    mean_toss: float | None = None
    well_days: int = 0
    vas_uncontrolled_days: int = 0
    vas_days: int = 0


# ─── Anket ────────────────────────────────────────────────────────────

class InstrumentOut(BaseModel):
    code: str
    name: str
    short_name: str
    version: str
    allergen_groups: list[str]
    age_min: int
    age_max: int
    respondent: str
    n_items: int
    scale_min: int
    scale_max: int
    recall: str
    higher_is_better: bool
    frequency: str
    interval_days: int = 90
    domain: str = "qol"
    condition: str | None = None
    eaaci_source: str = ""
    license: str
    license_holder: str
    reference: str
    reference_url: str | None = None
    turkish_validation: str | None
    turkish_validation_url: str | None = None
    available: bool
    unavailable_reason: str | None = None
    title: str | None = None
    instructions: str | None = None
    items: list[dict] | None = None
    options: list[dict] | None = None
    last_completed_at: datetime | None = None


class ResponseCreate(BaseModel):
    instrument: str = Field(max_length=30)
    course_id: uuid.UUID | None = None
    administered_at: datetime | None = None
    respondent: Literal["self", "caregiver", "child_with_caregiver"] = "self"
    answers: dict[str, float | list[str]]
    timepoint: Literal["baseline", "follow_up", "season_peak", "end_of_treatment"] | None = None


class ResponseOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    instrument: str
    instrument_version: str
    administered_at: datetime
    respondent: str
    answers: dict
    scores: dict
    timepoint: str | None
    course_id: uuid.UUID | None


# ─── Sokma ────────────────────────────────────────────────────────────

class StingCreate(BaseModel):
    course_id: uuid.UUID | None = None
    occurred_at: datetime
    insect: Literal["honeybee", "wasp", "hornet", "unknown"] = "unknown"
    insect_certainty: Literal["sure", "likely", "unsure"] | None = None
    body_site: str | None = Field(default=None, max_length=60)
    reaction: Literal["none", "local", "large_local", "systemic"]
    symptoms: list[str] = Field(default_factory=list, max_length=40)
    autoinjector_used: bool = False
    emergency_visit: bool = False
    hospitalized: bool = False
    notes: str | None = Field(default=None, max_length=2000)

    @field_validator("symptoms")
    @classmethod
    def _known(cls, v: list[str]) -> list[str]:
        bad = [s for s in v if s not in SYMPTOM_CODES and s not in LOCAL_CODES]
        if bad:
            raise ValueError(f"Bilinmeyen belirti kodu: {', '.join(bad)}")
        return v


class StingOut(StingCreate):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    wao_systemic_grade: int | None
    created_at: datetime


class ScheduleItemOut(BaseModel):
    code: str
    name: str
    short_name: str
    domain: str
    available: bool
    status: str                     # overdue | due | upcoming | not_available
    next_due: date
    last_completed: date | None
    interval_days: int
    frequency: str
    recall: str


class MeasurementIn(BaseModel):
    measured_on: date
    kind: Literal["fev1_l", "fev1_pct", "fvc_l", "fev1_fvc", "pef", "feno", "blood_eos", "total_ige"]
    value: float = Field(ge=0, le=100000)
    note: str | None = Field(default=None, max_length=300)


class MeasurementOut(MeasurementIn):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    source: str
    created_at: datetime


class PhotoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    reaction_id: uuid.UUID
    content_type: str
    size_bytes: int
    created_at: datetime


PauseReason = Literal["side_effect", "illness", "asthma_flare", "pregnancy", "surgery_dental", "vaccination",
                      "travel", "ran_out", "financial", "access_time", "no_benefit", "child_refused",
                      "family_refused", "doctor_decision", "other"]


class PauseCreate(BaseModel):
    start_date: date
    planned_end_date: date | None = None
    reason: PauseReason
    decided_by: Literal["doctor", "patient"] | None = None
    note: str | None = Field(default=None, max_length=500)


class PauseEnd(BaseModel):
    end_date: date
    resume_note: str | None = Field(default=None, max_length=300)


class PauseOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    course_id: uuid.UUID
    start_date: date
    end_date: date | None
    planned_end_date: date | None
    reason: str
    decided_by: str | None
    note: str | None
    resume_note: str | None
    created_at: datetime
