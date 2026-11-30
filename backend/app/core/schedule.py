"""Ölçek uygulama takvimi.

Her ölçeğin ilk uygulaması ilgili tedavinin başlangıcından `first_offset_days` sonra
(0 = başlangıç/bazal değerlendirme), sonrakiler son doldurmadan `interval_days` sonra
planlanır. Uygulamayı tedavi başladıktan sonra kullanmaya başlayan hasta için bazal
ölçek hemen "sırası gelmiş" görünür.
"""
from __future__ import annotations

from dataclasses import dataclass
from datetime import date, timedelta
from typing import Any, Iterable

from app.core.instruments import CATALOG, Instrument


@dataclass
class CourseInfo:
    allergen_group: str
    start_date: date
    has_asthma: bool = False
    has_autoinjector: bool = False
    route: str = "scit"


def applicable_courses(
    inst: Instrument, courses: list[CourseInfo], age: int | None, diagnoses: set[str] | frozenset = frozenset(),
) -> list[CourseInfo]:
    """Ölçeğin bu kişiye uygulanabildiği tedaviler (boşsa uygulanmaz)."""
    if age is not None and not (inst.age_min <= age <= inst.age_max):
        return []
    rel = [c for c in courses if c.allergen_group in inst.allergen_groups]
    if inst.code == "aai_readiness":
        rel = [c for c in courses if c.allergen_group == "venom" or c.has_autoinjector]
    if inst.condition == "asthma":
        rel = [c for c in rel if c.has_asthma or "asthma" in diagnoses]
    elif inst.condition == "slit":
        rel = [c for c in rel if c.route.startswith("slit")]
    elif inst.condition:
        rel = rel if inst.condition in diagnoses else []
    return rel


_applies = applicable_courses


def overdue_after(inst: Instrument) -> int:
    """Sırası geldikten kaç gün sonra 'gecikmiş' sayılır."""
    return max(7, inst.interval_days // 4)


def build(
    courses: Iterable[CourseInfo],
    age: int | None,
    last_done: dict[str, date],
    available: set[str],
    today: date | None = None,
    diagnoses: set[str] | frozenset = frozenset(),
) -> list[dict[str, Any]]:
    today = today or date.today()
    courses = list(courses)
    out: list[dict[str, Any]] = []
    for inst in CATALOG.values():
        rel = applicable_courses(inst, courses, age, diagnoses)
        if not rel:
            continue
        anchor = min(c.start_date for c in rel)
        last = last_done.get(inst.code)
        if last is None:
            next_due = anchor + timedelta(days=inst.first_offset_days)
        else:
            next_due = last + timedelta(days=inst.interval_days)
        if inst.code not in available:
            status = "not_available"
        elif next_due > today:
            status = "upcoming"
        elif last is not None and (today - next_due).days > overdue_after(inst):
            status = "overdue"
        else:
            status = "due"
        out.append({
            "code": inst.code,
            "name": inst.name,
            "short_name": inst.short_name,
            "domain": inst.domain,
            "available": inst.code in available,
            "status": status,
            "next_due": next_due,
            "last_completed": last,
            "interval_days": inst.interval_days,
            "frequency": inst.frequency,
            "recall": inst.recall,
        })
    # Yedek ölçek: asıl ölçeklerden biri uygulanabilir ve kullanılabilirse takvimden çıkar
    usable = {x["code"] for x in out if x["available"]}
    out = [x for x in out if not (set(CATALOG[x["code"]].fallback_for) & usable)]
    order = {"overdue": 0, "due": 1, "upcoming": 2, "not_available": 3}
    out.sort(key=lambda x: (order[x["status"]], x["next_due"]))
    return out
