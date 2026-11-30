"""Kullanıcıya ait yüklenen dosyaların temizliği (hesap/çocuk profili silinince)."""
import shutil
from pathlib import Path

from app.config import settings


def purge_user_uploads(*user_ids) -> None:
    for uid in user_ids:
        shutil.rmtree(Path(settings.upload_dir) / "reactions" / str(uid), ignore_errors=True)
