import logging

import httpx

from app.core.config import Settings

logger = logging.getLogger("roamly.email")


async def send_otp_email(*, to_email: str, code: str, settings: Settings) -> bool:
    """Sends a transactional 6-digit OTP email via Resend in production, or logs in dev."""
    if not settings.resend_api_key:
        logger.info("DEV OTP for %s: %s", to_email, code)
        return False

    try:
        async with httpx.AsyncClient(timeout=6.0) as client:
            resp = await client.post(
                "https://api.resend.com/emails",
                headers={
                    "Authorization": f"Bearer {settings.resend_api_key}",
                    "Content-Type": "application/json",
                },
                json={
                    "from": settings.email_from_address,
                    "to": [to_email],
                    "subject": f"Mã xác thực Roamly của bạn: {code}",
                    "html": (
                        f"<h2>Mã đăng nhập Roamly</h2>"
                        f"<p>Mã OTP 6 số của bạn là: "
                        f"<strong style='font-size:22px;letter-spacing:4px'>{code}</strong></p>"
                        f"<p>Mã có hiệu lực trong 10 phút.</p>"
                    ),
                },
            )
            return resp.status_code in (200, 201)
    except Exception as exc:
        logger.warning("Failed to send OTP email via Resend: %s", exc)
        return False
