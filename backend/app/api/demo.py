"""Scheduled job that restores the public demo accounts.

Vercel Cron calls ``GET /api/cron/reset-demo`` once a day (see vercel.json) and
sends ``Authorization: Bearer <CRON_SECRET>``. Without CRON_SECRET configured
the endpoint does not exist.
"""

import hmac

from flask import current_app, jsonify, request

from app.api import bp
from app.api.helpers import error
from app.demo import reset_demo_data


@bp.get("/cron/reset-demo")
def reset_demo():
    secret = current_app.config.get("CRON_SECRET")
    if not secret:
        return error("Not found.", 404)
    supplied = request.headers.get("Authorization", "").encode()
    if not hmac.compare_digest(supplied, f"Bearer {secret}".encode()):
        return error("Not authorised.", 401)
    summary = reset_demo_data()
    current_app.logger.info("Demo data reset: %s", summary)
    return jsonify({"status": "ok", **summary})
