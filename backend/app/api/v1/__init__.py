from fastapi import APIRouter

from app.api.v1 import (
    ait,
    auth,
    children,
    clinical,
    education,
    environment,
    medications,
    notifications,
    profile,
    questionnaires,
    reports,
    study,
)
from app.api.v1.admin import router as admin_router

api_router = APIRouter(prefix="/api/v1")
api_router.include_router(auth.router, prefix="/auth", tags=["auth"])
api_router.include_router(profile.router, prefix="/profile", tags=["profile"])
api_router.include_router(children.router, prefix="/profile/children", tags=["children"])
api_router.include_router(education.router, prefix="/education", tags=["education"])
api_router.include_router(clinical.router, prefix="/clinical", tags=["clinical"])
api_router.include_router(ait.courses, prefix="/courses", tags=["ait"])
api_router.include_router(ait.doses, prefix="/doses", tags=["ait"])
api_router.include_router(ait.reactions, prefix="/reactions", tags=["ait"])
api_router.include_router(ait.diary, prefix="/diary", tags=["ait"])
api_router.include_router(ait.measurements, prefix="/measurements", tags=["ait"])
api_router.include_router(ait.stings, prefix="/stings", tags=["venom"])
api_router.include_router(ait.reference, prefix="/reference", tags=["reference"])
api_router.include_router(questionnaires.router, prefix="/questionnaires", tags=["questionnaires"])
api_router.include_router(medications.router, prefix="/medications", tags=["medications"])
api_router.include_router(environment.router, prefix="/environment", tags=["environment"])
api_router.include_router(reports.router, prefix="/reports", tags=["reports"])
api_router.include_router(notifications.router, prefix="/notifications", tags=["notifications"])
api_router.include_router(study.router, prefix="/study", tags=["study"])
api_router.include_router(admin_router, prefix="/admin", tags=["admin"])


@api_router.get("/health", tags=["health"])
async def health_v1() -> dict[str, str]:
    return {"status": "ok", "app": "tolera"}
