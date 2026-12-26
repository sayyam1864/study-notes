"""REST API blueprint, mounted at ``/api``."""

from flask import Blueprint

bp = Blueprint("api", __name__)

# Route modules register themselves on ``bp`` when imported.
from app.api import auth, demo, files, notes, sharing, subjects  # noqa: E402,F401


@bp.get("/health")
def health():
    return {"status": "ok"}
