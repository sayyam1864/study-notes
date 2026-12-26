import re

from sqlalchemy import func

from app import db
from app.api import bp
from app.api.helpers import error, json_body, token_required
from app.models import Note, Subject, User

HEX_COLOR = re.compile(r"^#[0-9A-Fa-f]{6}$")
ICONS = {
    "book", "code", "science", "math", "language", "history", "art", "music",
    "business", "health", "design", "globe", "brain", "star",
}


def _validate(data: dict, partial: bool):
    """Return ``(clean_fields, error_response)``."""
    clean = {}
    if "name" in data or not partial:
        name = str(data.get("name") or "").strip()
        if not name:
            return None, error("Subject name is required.")
        if len(name) > 60:
            return None, error("Subject name must be 60 characters or fewer.")
        clean["name"] = name
    if "color" in data:
        color = str(data.get("color") or "")
        if not HEX_COLOR.match(color):
            return None, error("Colour must be a hex value like #8B5CF6.")
        clean["color"] = color.upper()
    if "icon" in data:
        icon = str(data.get("icon") or "")
        if icon not in ICONS:
            return None, error("Unknown icon.")
        clean["icon"] = icon
    return clean, None


def _name_taken(user: User, name: str, exclude_id: int | None = None) -> bool:
    query = Subject.query.filter(Subject.user_id == user.id, func.lower(Subject.name) == name.lower())
    if exclude_id is not None:
        query = query.filter(Subject.id != exclude_id)
    return query.first() is not None


@bp.get("/subjects")
@token_required
def list_subjects(current_user: User):
    counts = dict(
        db.session.query(Note.subject_id, func.count(Note.id))
        .filter(Note.user_id == current_user.id, Note.subject_id.isnot(None))
        .group_by(Note.subject_id)
        .all()
    )
    subjects = Subject.query.filter_by(user_id=current_user.id).order_by(func.lower(Subject.name)).all()
    return {"subjects": [s.to_dict(counts.get(s.id, 0)) for s in subjects]}


@bp.post("/subjects")
@token_required
def create_subject(current_user: User):
    clean, err = _validate(json_body(), partial=False)
    if err:
        return err
    if _name_taken(current_user, clean["name"]):
        return error("You already have a subject with this name.", 409)
    subject = Subject(user_id=current_user.id, **clean)
    db.session.add(subject)
    db.session.commit()
    return subject.to_dict(0), 201


def _owned_subject(user: User, subject_id: int):
    subject = db.session.get(Subject, subject_id)
    if subject is None or subject.user_id != user.id:
        return None, error("Subject not found.", 404)
    return subject, None


@bp.route("/subjects/<int:subject_id>", methods=["PUT", "PATCH"])
@token_required
def update_subject(current_user: User, subject_id: int):
    subject, err = _owned_subject(current_user, subject_id)
    if err:
        return err
    clean, err = _validate(json_body(), partial=True)
    if err:
        return err
    if "name" in clean and _name_taken(current_user, clean["name"], exclude_id=subject.id):
        return error("You already have a subject with this name.", 409)
    for key, value in clean.items():
        setattr(subject, key, value)
    db.session.commit()
    return subject.to_dict()


@bp.delete("/subjects/<int:subject_id>")
@token_required
def delete_subject(current_user: User, subject_id: int):
    """Delete a subject. Its notes are kept and become unfiled."""
    subject, err = _owned_subject(current_user, subject_id)
    if err:
        return err
    Note.query.filter_by(subject_id=subject.id).update({"subject_id": None})
    db.session.delete(subject)
    db.session.commit()
    return {"message": "Subject deleted. Its notes were kept."}
