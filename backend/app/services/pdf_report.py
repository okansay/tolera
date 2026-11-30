"""Hekime AİT takip raporu (ReportLab, Türkçe karakterler için DejaVu Sans)."""
import io
import logging
import uuid
from datetime import date, datetime, timedelta, timezone
from statistics import mean
from xml.sax.saxutils import escape as _esc
from zoneinfo import ZoneInfo

from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle, getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Paragraph, SimpleDocTemplate, Spacer, Table, TableStyle
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import ait_scoring as scr
from app.core import instruments as ins
from app.core.ait_scoring import LOCAL_CODES, SYMPTOM_CODES
from app.core.labels import ALLERGEN_LABELS
from app.db.models.ait import (
    AitCourse,
    AitDose,
    AitReaction,
    DiaryEntry,
    QuestionnaireResponse,
    StingEvent,
)
from app.db.models.medication import Medication
from app.db.models.profile import Profile

log = logging.getLogger(__name__)
_FONT: str | None = None

ROUTE = {"scit": "Subkutan (SCIT)", "slit_drops": "Dil altı damla", "slit_tablet": "Dil altı tablet"}
PHASE = {"initiation": "Başlangıç", "buildup": "Yükseltme (doz artırma)", "maintenance": "İdame", "completed": "Tamamlandı",
         "stopped": "Bırakıldı"}
GROUP = {"aero": "Aeroalerjen", "venom": "Venom"}
CATEGORY = {"local_slit": "Lokal (SLIT)", "local_scit": "Lokal (enjeksiyon yeri)",
            "large_local": "Büyük lokal (>10 cm)", "systemic": "Sistemik"}
INSECT = {"honeybee": "Bal arısı", "wasp": "Yaban arısı", "hornet": "Eşek arısı",
          "unknown": "Bilinmiyor"}
STING_REACTION = {"none": "Reaksiyon yok", "local": "Lokal", "large_local": "Büyük lokal",
                  "systemic": "Sistemik"}


def _font() -> str:
    global _FONT
    if _FONT:
        return _FONT
    for path in ("app/templates/fonts/DejaVuSans.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        try:
            pdfmetrics.registerFont(TTFont("DejaVuSans", path))
            pdfmetrics.registerFont(TTFont("DejaVuSans-Bold", path.replace(".ttf", "-Bold.ttf")))
            _FONT = "DejaVuSans"
            return _FONT
        except Exception:  # noqa: BLE001
            continue
    _FONT = "Helvetica"
    return _FONT


TZ = ZoneInfo("Europe/Istanbul")


def _timeline_chart(tl: dict, font: str):
    """Ortak x ekseni (aylar) üzerinde üst üste paneller: AİT dozu, CSMS/dMS, astım kontrolü,
    kurtarıcı, FEV1 %, FeNO, sistemik reaksiyon."""
    from reportlab.graphics.shapes import Drawing, Line, Rect, String

    months = tl["monthly"]
    n = max(len(months), 1)
    W, left, right = 17 * cm, 3.2 * cm, 0.3 * cm
    pw = W - left - right
    panels = [
        ("AİT dozu (adet)", [m["doses"] for m in months], "bar", "#0F766E"),
        ("CSMS (0–6)", [m["csms"] for m in months], "line", "#2563EB"),
        ("İlaç skoru dMS (0–3)", [m["dms"] for m in months], "line", "#D97706"),
        ("Astım kontrol", [m["asthma_control"]["value"] if m["asthma_control"] else None for m in months], "line", "#7C3AED"),
        ("Kurtarıcı (puf/ay)", [m["reliever_puffs"] for m in months], "bar", "#DC2626"),
        ("FEV1 (% beklenen)", [m["fev1_pct"] for m in months], "line", "#059669"),
        ("FeNO (ppb)", [m["feno"] for m in months], "line", "#9333EA"),
        ("Sistemik reaksiyon", [m["systemic"] for m in months], "bar", "#B91C1C"),
    ]
    ph, gap = 1.25 * cm, 0.25 * cm
    H = len(panels) * (ph + gap) + 0.8 * cm
    d = Drawing(W, H)
    step = pw / n
    for i, (label, vals, kind, color) in enumerate(panels):
        y0 = H - (i + 1) * (ph + gap)
        d.add(Rect(left, y0, pw, ph, fillColor=colors.HexColor("#FAFAFB"), strokeColor=colors.HexColor("#E5E7EB"), strokeWidth=0.4))
        d.add(String(2, y0 + ph / 2 - 3, label, fontName=font, fontSize=7, fillColor=colors.HexColor("#374151")))
        nums = [v for v in vals if v is not None]
        if not nums:
            d.add(String(left + 4, y0 + ph / 2 - 3, "veri yok", fontName=font, fontSize=6.5, fillColor=colors.HexColor("#9CA3AF")))
            continue
        hi = max(nums) or 1
        d.add(String(left - 2, y0 + ph - 7, f"{hi:g}", fontName=font, fontSize=5.5, textAnchor="end", fillColor=colors.HexColor("#6B7280")))
        prev = None
        for j, v in enumerate(vals):
            cx = left + step * (j + 0.5)
            if v is None:
                prev = None if kind == "line" else prev
                continue
            h = (v / hi) * (ph - 4)
            if kind == "bar":
                if v <= 0:
                    continue
                bw = min(step * 0.6, 0.6 * cm)
                d.add(Rect(cx - bw / 2, y0 + 1, bw, max(h, 0.5), fillColor=colors.HexColor(color), strokeColor=None))
            else:
                py = y0 + 2 + h
                if prev:
                    d.add(Line(prev[0], prev[1], cx, py, strokeColor=colors.HexColor(color), strokeWidth=1.2))
                d.add(Rect(cx - 1.2, py - 1.2, 2.4, 2.4, fillColor=colors.HexColor(color), strokeColor=None))
                prev = (cx, py)
    for j, m in enumerate(months):
        if n > 14 and j % 2:
            continue
        d.add(String(left + step * (j + 0.5), 4, m["month"][2:].replace("-", "/"), fontName=font, fontSize=6,
                     textAnchor="middle", fillColor=colors.HexColor("#4B5563")))
    return d


def _avg(xs):
    xs = [x for x in xs if x is not None]
    return round(mean(xs), 2) if xs else None


def _fmt(v, nd=2):
    return "—" if v is None else (f"{v:.{nd}f}" if isinstance(v, float) else str(v))


def _table(rows, font, widths=None):
    t = Table(rows, hAlign="LEFT", colWidths=widths, repeatRows=1)
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, 0), colors.HexColor("#EEF2F7")),
        ("FONTNAME", (0, 0), (-1, -1), font),
        ("FONTSIZE", (0, 0), (-1, -1), 8.5),
        ("GRID", (0, 0), (-1, -1), 0.25, colors.HexColor("#D9DEE7")),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
    ]))
    return t


async def build_pdf_for_user(
    db: AsyncSession, user_id: uuid.UUID, date_from: date, date_to: date, include: list[str]
) -> bytes:
    font = _font()
    bold = "DejaVuSans-Bold" if font == "DejaVuSans" else "Helvetica-Bold"
    ss = getSampleStyleSheet()
    title = ParagraphStyle("t", parent=ss["Title"], fontName=bold, fontSize=18,
                           textColor=colors.HexColor("#0F4C5C"))
    h2 = ParagraphStyle("h2", parent=ss["Heading2"], fontName=bold, fontSize=12.5,
                        textColor=colors.HexColor("#1F2433"), spaceBefore=10)
    body = ParagraphStyle("b", parent=ss["BodyText"], fontName=font, fontSize=9.5, leading=13)
    small = ParagraphStyle("s", parent=body, fontSize=8, textColor=colors.HexColor("#555B66"))

    t0 = datetime.combine(date_from, datetime.min.time(), timezone.utc)
    t1 = datetime.combine(date_to, datetime.max.time(), timezone.utc)

    profile = await db.scalar(select(Profile).where(Profile.user_id == user_id))
    name = f"{profile.first_name} {profile.last_name}" if profile else "Hasta"

    buf = io.BytesIO()
    doc = SimpleDocTemplate(buf, pagesize=A4, leftMargin=1.8 * cm, rightMargin=1.8 * cm,
                            topMargin=1.6 * cm, bottomMargin=1.6 * cm,
                            title="AiTakip AİT Takip Raporu", author="AiTakip")
    s: list = [Paragraph("AiTakip — Alerjen İmmünoterapisi Takip Raporu", title), Spacer(1, 6)]
    s.append(Paragraph(f"<b>Hasta:</b> {_esc(name)}"
                       + (f" · <b>Doğum tarihi:</b> {profile.birth_date:%d.%m.%Y}" if profile else ""),
                       body))
    s.append(Paragraph(f"<b>Rapor aralığı:</b> {date_from:%d.%m.%Y} – {date_to:%d.%m.%Y} · "
                       f"<b>Oluşturulma:</b> {datetime.now():%d.%m.%Y %H:%M}", body))
    s.append(Paragraph("Veriler hasta/ebeveyn beyanıdır. Reaksiyon dereceleri belirti işaretlerinden "
                       "otomatik önerilmiştir; hekim değerlendirmesi esastır.", small))

    courses = (await db.execute(
        select(AitCourse).where(AitCourse.user_id == user_id).order_by(AitCourse.start_date)
    )).scalars().all()

    if "summary" in include and profile:
        from app.api.v1.ait import _asthma_control, _course_view
        from app.api.v1.clinical import DIAGNOSIS_LABELS
        from app.core.labels import SKIP_REASONS
        from app.services.questionnaire_schedule import age_years

        s.append(Paragraph("Klinik özet", h2))
        dx = ", ".join(DIAGNOSIS_LABELS.get(d, d) for d in (profile.diagnoses or [])) or "—"
        bmi = (round(profile.weight_kg / (profile.height_cm / 100) ** 2, 1)
               if profile.weight_kg and profile.height_cm else None)
        ac = await _asthma_control(db, user_id)
        s.append(Paragraph(
            f"<b>Yaş:</b> {age_years(profile.birth_date)} · <b>Kilo/boy:</b> {_fmt(profile.weight_kg, 1)} kg / "
            f"{_fmt(profile.height_cm, 0)} cm" + (f" (VKİ {bmi})" if bmi else "")
            + (f", ölçüm {profile.anthropometry_date:%d.%m.%Y}" if profile.anthropometry_date else "")
            + f" · <b>Tanılar:</b> {_esc(dx)}"
            + (f" · <b>Astım kontrolü:</b> {_esc(str(ac.get('interpretation') or ac.get('total')))} "
               f"({ins.CATALOG[ac['instrument']].short_name}, {ac['at'][:10]})" if ac else ""), body))
        rows = [["Tedavi", "Faz", "Son uygulama", "Sonraki", "Uyum", "Son reaksiyon"]]
        for c in [c for c in courses if c.is_active]:
            v = await _course_view(db, c, ac)
            site = {"left_arm": "sol kol", "right_arm": "sağ kol"}.get(v.last_site or "", "")
            last = (f"{v.last_dose_at.astimezone(TZ):%d.%m.%Y %H:%M}" if v.last_dose_at else "—") + (f" · {site}" if site else "")
            if c.route == "scit":
                adh = f"zamanında %{_fmt(v.on_time_pct, 0)}" if v.on_time_pct is not None else "—"
                nxt = (f"{v.next_dose_due.astimezone(TZ):%d.%m.%Y}" if v.next_dose_due else "—") + (
                    f" · öneri: {'sağ' if v.suggested_site == 'right_arm' else 'sol'} kol" if v.suggested_site else "")
            else:
                adh = (f"kayıt %{_fmt(v.adherence_30d, 0)} (30 g) / %{_fmt(v.adherence_90d, 0)} (90 g)"
                       + (f"; öz bildirim %{_fmt(v.self_reported_adherence_4w, 0)}" if v.self_reported_adherence_4w is not None else ""))
                nxt = f"günlük {c.daily_time or ''}".strip()
            lr = v.last_reaction
            lrt = "—" if not lr else f"{lr['at'][:10]} · {CATEGORY.get(lr['category'], lr['category'])}" + (
                f" WAO {lr['wao_systemic_grade']}" if lr.get("wao_systemic_grade") else "")
            rows.append([Paragraph(_esc(f"{ROUTE.get(c.route, c.route)} — {c.product_name or ''}"), small),
                         PHASE.get(c.phase, c.phase), Paragraph(_esc(last), small), Paragraph(_esc(nxt), small),
                         Paragraph(_esc(adh), small), Paragraph(_esc(lrt), small)])
            if v.pauses:
                from app.core.labels import PAUSE_REASONS
                ptxt = "; ".join(
                    f"{p_['start_date'][8:10]}.{p_['start_date'][5:7]}.{p_['start_date'][:4]}–"
                    + (f"{p_['end_date'][8:10]}.{p_['end_date'][5:7]}.{p_['end_date'][:4]}" if p_["end_date"] else "sürüyor")
                    + f" ({p_['days']} gün): {PAUSE_REASONS.get(p_['reason'], p_['reason'])}"
                    for p_ in v.pauses[:6])
                rows.append([Paragraph("↳ ara verme", small), "", Paragraph(_esc(ptxt), small), "", "", ""])
            reasons = {**v.skip_reasons_30d}
            for k, n in v.self_reported_reasons.items():
                reasons[k] = reasons.get(k, 0) + n
            if reasons:
                rows.append([Paragraph("↳ kaçırma nedenleri", small), "", Paragraph(_esc(", ".join(
                    f"{SKIP_REASONS.get(k, k)} ({n})" for k, n in sorted(reasons.items(), key=lambda x: -x[1]))), small), "", "", ""])
        if len(rows) > 1:
            s.append(_table(rows, font, [3.6 * cm, 2 * cm, 3.2 * cm, 2.8 * cm, 3.4 * cm, 2.6 * cm]))

    if "timeline" in include:
        from app.services.timeline import build_timeline
        tl = await build_timeline(db, user_id, date_from, date_to)
        s.append(Paragraph("Birleşik seyir (aylık)", h2))
        s.append(_timeline_chart(tl, font))
        rows = [[Paragraph(x, small) for x in ("Ay", "AİT dozu", "CSMS", "TNSS", "dMS", "Kurtarıcı puf / gün", "Astım kontrol", "FEV1 %", "FeNO", "Sistemik rx")]]
        for m in tl["monthly"]:
            ac_ = m["asthma_control"]
            rows.append([m["month"], str(m["doses"]), _fmt(m["csms"]), _fmt(m["tnss"]), _fmt(m["dms"]),
                         f"{m['reliever_puffs']}/{m['reliever_days']}" if m["reliever_puffs"] is not None else "—",
                         Paragraph(_esc(f"{ins.CATALOG[ac_['instrument']].short_name} {_fmt(ac_['value'])}") if ac_ else "—", small),
                         _fmt(m["fev1_pct"], 0), _fmt(m["feno"], 0), str(m["systemic"])])
        s.append(_table(rows, font, [1.6 * cm, 1.5 * cm, 1.4 * cm, 1.4 * cm, 1.2 * cm, 2.4 * cm, 3 * cm, 1.4 * cm, 1.3 * cm, 1.3 * cm]))

    if "courses" in include:
        s.append(Paragraph("İmmünoterapi tedavileri", h2))
        if courses:
            rows = [["Grup / alerjen", "Ürün", "Yol / protokol", "Faz", "Başlangıç", "Plan. bitiş"]]
            for c in courses:
                rows.append([
                    Paragraph(f"{GROUP.get(c.allergen_group)}: {_esc(', '.join(ALLERGEN_LABELS.get(a, a) for a in c.allergens))}", small),
                    Paragraph(_esc(c.product_name or "—"), small),
                    Paragraph(f"{ROUTE.get(c.route, c.route)}<br/>{_esc(c.protocol or '')}", small),
                    PHASE.get(c.phase, c.phase),
                    f"{c.start_date:%d.%m.%Y}",
                    f"{c.planned_end_date:%d.%m.%Y}" if c.planned_end_date else "—",
                ])
            s.append(_table(rows, font, [4.2 * cm, 3.4 * cm, 3.2 * cm, 2 * cm, 2 * cm, 2 * cm]))
            for c in courses:
                if c.allergen_group == "venom":
                    s.append(Paragraph(
                        f"Venom: bazal triptaz {_fmt(c.baseline_tryptase, 1)} µg/L · "
                        f"tedavi öncesi en ağır reaksiyon WAO {_fmt(c.index_reaction_grade)} · "
                        f"otoenjektör {'var' if c.has_autoinjector else 'yok/bildirilmedi'}"
                        + (f" (SKT {c.autoinjector_expiry:%d.%m.%Y})" if c.autoinjector_expiry else ""),
                        small))
        else:
            s.append(Paragraph("Kayıtlı tedavi yok.", body))

    if "adherence" in include and courses:
        s.append(Paragraph("Doz uyumu", h2))
        doses = (await db.execute(
            select(AitDose).where(AitDose.user_id == user_id,
                                  AitDose.taken_at.between(t0, t1) | AitDose.scheduled_at.between(t0, t1))
        )).scalars().all()
        rows = [["Tedavi", "Uygulanan", "Atlanan", "Uyum / son doz"]]
        span = (date_to - date_from).days + 1
        for c in courses:
            cd = [d for d in doses if d.course_id == c.id]
            taken = [d for d in cd if d.status == "taken"]
            missed = [d for d in cd if d.status == "missed"]
            if c.route == "scit":
                last = max((d.taken_at for d in taken if d.taken_at), default=None)
                extra = f"son: {last:%d.%m.%Y}" if last else "—"
            else:
                start = max(c.start_date, date_from)
                days = (min(date_to, c.end_date or date_to) - start).days + 1
                tdays = len({d.taken_at.date() for d in taken if d.taken_at})
                extra = f"%{round(tdays / days * 100)} ({tdays}/{days} gün)" if days > 0 else "—"
            rows.append([Paragraph(_esc(c.product_name or ROUTE.get(c.route, "")), small),
                         str(len(taken)), str(len(missed)), extra])
        s.append(_table(rows, font, [7 * cm, 2.5 * cm, 2.5 * cm, 5 * cm]))
        if span > 0:
            s.append(Spacer(1, 2))

    if "diary" in include:
        s.append(Paragraph("Semptom–ilaç günlüğü (EAACI CSMS, MASK-air VAS)", h2))
        entries = (await db.execute(
            select(DiaryEntry).where(DiaryEntry.user_id == user_id,
                                     DiaryEntry.entry_date.between(date_from, date_to))
            .order_by(DiaryEntry.entry_date)
        )).scalars().all()
        if entries:
            s.append(Paragraph(
                f"Kayıt günü: <b>{len(entries)}</b> / {(date_to - date_from).days + 1} · "
                f"ort. dSS {_fmt(_avg([e.dss for e in entries]))} (0–3) · "
                f"ort. dMS {_fmt(_avg([e.dms for e in entries]))} (0–3) · "
                f"<b>ort. CSMS {_fmt(_avg([e.csms for e in entries]))}</b> (0–6) · "
                f"ort. VAS genel {_fmt(_avg([e.vas_global for e in entries]), 0)}/100 · "
                f"belirtisiz gün {sum(1 for e in entries if e.dss == 0)} · "
                f"ilaçsız gün {sum(1 for e in entries if (e.dms or 0) == 0)} · "
                f"ort. TNSS {_fmt(_avg([scr.tnss(e) for e in entries]))} (0–12) · "
                f"ort. TOSS {_fmt(_avg([scr.toss(e) for e in entries]))} (0–6) · "
                f"iyi gün (ilaçsız ve semptom ≤2) {sum(1 for e in entries if scr.is_well_day(e))} · "
                f"VAS ≥50 (kontrolsüz) gün {sum(1 for e in entries if (e.vas_global or 0) >= scr.VAS_UNCONTROLLED)}", body))
            # Haftalık özet
            weeks: dict[date, list[DiaryEntry]] = {}
            for e in entries:
                wk = e.entry_date - timedelta(days=e.entry_date.weekday())
                weeks.setdefault(wk, []).append(e)
            rows = [["Hafta", "Gün", "dSS", "dMS", "CSMS", "VAS genel", "VAS burun", "VAS göz"]]
            for wk, es in sorted(weeks.items()):
                rows.append([f"{wk:%d.%m.%Y}", str(len(es)), _fmt(_avg([e.dss for e in es])),
                             _fmt(_avg([e.dms for e in es])), _fmt(_avg([e.csms for e in es])),
                             _fmt(_avg([e.vas_global for e in es]), 0),
                             _fmt(_avg([e.vas_nose for e in es]), 0),
                             _fmt(_avg([e.vas_eyes for e in es]), 0)])
            s.append(_table(rows, font))
        else:
            s.append(Paragraph("Bu dönemde günlük kaydı yok.", body))

    if "reactions" in include:
        s.append(Paragraph("Yan etkiler (WAO 2013 SLIT lokal / WAO 2024 sistemik)", h2))
        rx = (await db.execute(
            select(AitReaction).where(AitReaction.user_id == user_id,
                                      AitReaction.occurred_at.between(t0, t1))
            .order_by(AitReaction.occurred_at)
        )).scalars().all()
        if rx:
            rows = [["Tarih", "Tür", "Derece", "Başlangıç", "Belirtiler", "Tedavi"]]
            for r in rx:
                labels = [SYMPTOM_CODES[x][2] if x in SYMPTOM_CODES else LOCAL_CODES.get(x, x)
                          for x in r.symptoms]
                grade = (f"WAO {r.wao_systemic_grade}" if r.wao_systemic_grade
                         else (f"SLIT {r.wao_slit_grade}" if r.wao_slit_grade else "—"))
                if r.local_size_mm:
                    grade += f" · {r.local_size_mm} mm"
                rows.append([f"{r.occurred_at:%d.%m.%Y %H:%M}", CATEGORY.get(r.category, r.category),
                             grade, f"{r.onset_minutes} dk" if r.onset_minutes is not None else "—",
                             Paragraph(_esc("; ".join(labels)), small),
                             Paragraph(_esc(", ".join(r.treatments)), small)])
            s.append(_table(rows, font, [2.6 * cm, 2.8 * cm, 2 * cm, 1.8 * cm, 5 * cm, 2.6 * cm]))
        else:
            s.append(Paragraph("Bu dönemde yan etki kaydı yok.", body))

    if "questionnaires" in include:
        s.append(Paragraph("Ölçekler", h2))
        qs = (await db.execute(
            select(QuestionnaireResponse).where(QuestionnaireResponse.user_id == user_id,
                                                QuestionnaireResponse.administered_at <= t1)
            .order_by(QuestionnaireResponse.instrument, QuestionnaireResponse.administered_at)
        )).scalars().all()
        if qs:
            rows = [["Ölçek", "Tarih", "Toplam", "Alt skorlar", "Yorum yönü"]]
            for q in qs:
                inst = ins.CATALOG.get(q.instrument)
                sub = {k: v for k, v in q.scores.items() if k not in ("total", "interpretation")}
                txt = ", ".join(f"{k}: {v}" for k, v in sub.items())
                if q.scores.get("interpretation"):
                    txt = f"{q.scores['interpretation']}" + (f" ({txt})" if txt else "")
                rows.append([inst.short_name if inst else q.instrument,
                             f"{q.administered_at:%d.%m.%Y}", _fmt(q.scores.get("total")),
                             Paragraph(_esc(txt), small),
                             "yüksek = iyi" if inst and inst.higher_is_better else "düşük = iyi"])
            s.append(_table(rows, font, [2.6 * cm, 2.2 * cm, 1.8 * cm, 7.4 * cm, 2.6 * cm]))
        else:
            s.append(Paragraph("Ölçek yanıtı yok.", body))
        from app.services.questionnaire_schedule import schedule_for
        pend = [x for x in await schedule_for(db, user_id) if x["status"] in ("due", "overdue")]
        if pend:
            s.append(Paragraph(
                "Takvime göre bekleyen ölçekler: " + ", ".join(
                    f"{x['short_name']} ({'gecikmiş' if x['status'] == 'overdue' else 'sırası geldi'})" for x in pend),
                small))

    if "stings" in include and any(c.allergen_group == "venom" for c in courses):
        s.append(Paragraph("Arazi sokmaları", h2))
        st = (await db.execute(
            select(StingEvent).where(StingEvent.user_id == user_id,
                                     StingEvent.occurred_at.between(t0, t1))
            .order_by(StingEvent.occurred_at)
        )).scalars().all()
        if st:
            rows = [["Tarih", "Böcek", "Reaksiyon", "WAO", "Otoenjektör", "Acil"]]
            for x in st:
                rows.append([f"{x.occurred_at:%d.%m.%Y}", INSECT.get(x.insect, x.insect),
                             STING_REACTION.get(x.reaction, x.reaction), _fmt(x.wao_systemic_grade),
                             "evet" if x.autoinjector_used else "hayır",
                             "evet" if x.emergency_visit else "hayır"])
            s.append(_table(rows, font))
        else:
            s.append(Paragraph("Bu dönemde sokma bildirilmedi.", body))

    if "medications" in include:
        meds = (await db.execute(
            select(Medication).where(Medication.user_id == user_id, Medication.is_active.is_(True))
        )).scalars().all()
        if meds:
            s.append(Paragraph("Semptomatik / eşlik eden ilaçlar", h2))
            rows = [["İlaç", "Doz", "Kullanım"]]
            for m in meds:
                rows.append([Paragraph(_esc(m.name), small), _esc(m.dose or "—"),
                             {"regular": "Düzenli", "as_needed": "Gerektiğinde",
                              "both": "Düzenli + gerektiğinde"}.get(m.usage or "", "—")])
            s.append(_table(rows, font, [8 * cm, 4 * cm, 5 * cm]))

    s.append(Spacer(1, 10))
    s.append(Paragraph("Bu rapor AiTakip uygulamasında hasta tarafından oluşturulmuştur "
                       "(ait.turkpediatri.com). Tanı ve tedavi kararı yerine geçmez.", small))
    doc.build(s)
    return buf.getvalue()
