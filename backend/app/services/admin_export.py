"""Excel dışa aktarım (openpyxl).

Her rapor bir ya da birden çok sayfadan oluşur: {"Sayfa adı": (başlıklar, satırlar)}.
Tarih/saatler Türkiye saatine çevrilir (Excel saat dilimi tutmaz); başlık
satırı dondurulur, filtre eklenir, sütun genişlikleri içeriğe göre ayarlanır.
"""
from __future__ import annotations

import io
from datetime import date, datetime
from decimal import Decimal
from typing import Any, Iterable, Sequence
from zoneinfo import ZoneInfo

from fastapi.responses import StreamingResponse
from openpyxl import Workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.utils import get_column_letter

TZ = ZoneInfo("Europe/Istanbul")
_HEAD_FILL = PatternFill("solid", fgColor="E3F6F7")
_HEAD_FONT = Font(bold=True, color="0F6E78")

Sheet = tuple[Sequence[str], Iterable[Sequence[Any]]]


def _cell(v: Any) -> Any:
    if isinstance(v, datetime):
        if v.tzinfo is not None:
            v = v.astimezone(TZ)
        return v.replace(tzinfo=None, microsecond=0)
    if isinstance(v, Decimal):
        return float(v)
    if isinstance(v, bool):
        return "Evet" if v else "Hayır"
    if isinstance(v, (list, tuple)):
        return ", ".join(str(x) for x in v)
    if isinstance(v, dict):
        return str(v)
    return v


def build_workbook(sheets: dict[str, Sheet]) -> bytes:
    wb = Workbook()
    wb.remove(wb.active)
    for name, (headers, rows) in sheets.items():
        ws = wb.create_sheet(title=name[:31])
        ws.append(list(headers))
        for c in ws[1]:
            c.fill, c.font = _HEAD_FILL, _HEAD_FONT
            c.alignment = Alignment(vertical="center", wrap_text=True)
        widths = [len(str(h)) for h in headers]
        for r in rows:
            vals = [_cell(v) for v in r]
            ws.append(vals)
            for i, v in enumerate(vals):
                if i < len(widths):
                    widths[i] = max(widths[i], min(len(str(v)) if v is not None else 0, 60))
        for i, w in enumerate(widths, start=1):
            ws.column_dimensions[get_column_letter(i)].width = max(9, w + 2)
            for c in ws[get_column_letter(i)][1:]:
                if isinstance(c.value, datetime):
                    c.number_format = "dd.mm.yyyy hh:mm"
                elif isinstance(c.value, date):
                    c.number_format = "dd.mm.yyyy"
        ws.freeze_panes = "A2"
        if ws.max_row > 1:
            ws.auto_filter.ref = ws.dimensions
    buf = io.BytesIO()
    wb.save(buf)
    return buf.getvalue()


def workbook_response(sheets: dict[str, Sheet], filename: str) -> StreamingResponse:
    data = build_workbook(sheets)
    return StreamingResponse(
        iter([data]),
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": f'attachment; filename="{filename}"'},
    )
