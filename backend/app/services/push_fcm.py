"""FCM push helper — used by Celery reminder tasks."""
import logging

from pyfcm import FCMNotification

from app.config import settings

log = logging.getLogger(__name__)

_client: FCMNotification | None = None


def _fcm() -> FCMNotification | None:
    global _client
    if not settings.fcm_server_key:
        return None
    if _client is None:
        _client = FCMNotification(api_key=settings.fcm_server_key)
    return _client


def send_to_token(
    token: str,
    title: str,
    body: str,
    data: dict | None = None,
) -> bool:
    fcm = _fcm()
    if fcm is None:
        log.warning("FCM_SERVER_KEY not set — push disabled")
        return False
    try:
        fcm.notify_single_device(
            registration_id=token,
            message_title=title,
            message_body=body,
            data_message=data or {},
        )
        return True
    except Exception as e:  # noqa: BLE001
        log.error("FCM push failed for token=%s…: %s", token[:10], e)
        return False


def send_to_user_tokens(
    tokens: list[str],
    title: str,
    body: str,
    data: dict | None = None,
) -> int:
    sent = 0
    for t in tokens:
        if send_to_token(t, title, body, data):
            sent += 1
    return sent
