import re
from datetime import datetime, timedelta, timezone
from functools import wraps

import jwt
from flask import current_app, jsonify, request

from app import db
from app.models import Note, SharedNote, User

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def error(message: str, status: int = 400):
    return jsonify({"error": message}), status


def json_body() -> dict:
    data = request.get_json(silent=True)
    return data if isinstance(data, dict) else {}


def generate_token(user_id: int) -> str:
    now = datetime.now(timezone.utc)
    payload = {
        "sub": str(user_id),
        "iat": now,
        "exp": now + timedelta(hours=current_app.config["JWT_EXPIRY_HOURS"]),
    }
    return jwt.encode(payload, current_app.config["JWT_SECRET_KEY"], algorithm="HS256")


def token_required(view):
    """Validate the ``Authorization: Bearer <jwt>`` header and pass ``current_user``."""

    @wraps(view)
    def wrapper(*args, **kwargs):
        header = request.headers.get("Authorization", "")
        if not header.startswith("Bearer "):
            return error("Please sign in to continue.", 401)
        token = header.split(" ", 1)[1].strip()
        try:
            payload = jwt.decode(token, current_app.config["JWT_SECRET_KEY"], algorithms=["HS256"])
            user_id = int(payload["sub"])
        except jwt.ExpiredSignatureError:
            return error("Your session has expired. Please sign in again.", 401)
        except (jwt.InvalidTokenError, KeyError, ValueError):
            return error("Invalid session. Please sign in again.", 401)

        user = db.session.get(User, user_id)
        if user is None:
            return error("Account not found. Please sign in again.", 401)
        return view(user, *args, **kwargs)

    return wrapper


def owned_note_or_error(user: User, note_id: int):
    """Return ``(note, None)`` if ``user`` owns the note, else ``(None, error_response)``."""
    note = db.session.get(Note, note_id)
    if note is None:
        return None, error("Note not found.", 404)
    if note.user_id != user.id:
        return None, error("You don't have access to this note.", 403)
    return note, None


def can_read_note(user: User, note: Note) -> bool:
    if note.user_id == user.id:
        return True
    return (
        SharedNote.query.filter_by(note_id=note.id, shared_with_user_id=user.id).first()
        is not None
    )
