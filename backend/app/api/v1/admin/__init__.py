"""Yönetim paneli API'si (/api/v1/admin)."""
from fastapi import APIRouter

from . import core, studies

router = APIRouter()
router.include_router(core.router)
router.include_router(studies.router)
