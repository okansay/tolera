from app.main import app


def test_health_endpoint_exists() -> None:
    routes = {r.path for r in app.routes}
    assert "/health" in routes
    assert "/api/v1/health" in routes


def test_routers_mounted() -> None:
    routes = {r.path for r in app.routes}
    for path in (
        "/api/v1/auth/register",
        "/api/v1/courses/",
        "/api/v1/doses/",
        "/api/v1/reactions/",
        "/api/v1/diary/",
        "/api/v1/diary/summary",
        "/api/v1/stings/",
        "/api/v1/questionnaires/catalog",
        "/api/v1/questionnaires/responses",
        "/api/v1/reference/",
        "/api/v1/reports/send",
    ):
        assert path in routes, path
