import json

from flask import request

from app import db
from app.api import bp
from app.api.helpers import can_read_note, error, json_body, owned_note_or_error, token_required
from app.models import File, Note, Subject, User, utcnow

MAX_TITLE = 255


def _delta_to_text(delta) -> str:
    """Extract plain text from a Quill Delta (list of ops or {"ops": [...]})."""
    ops = delta.get("ops", []) if isinstance(delta, dict) else delta
    parts = []
    for op in ops or []:
        insert = op.get("insert") if isinstance(op, dict) else None
        if isinstance(insert, str):
            parts.append(insert)
    return "".join(parts).strip()


def _apply_fields(note: Note, data: dict, user: User):
    """Copy editable fields from ``data`` onto ``note``. Returns an error response or None."""
    if "title" in data:
        title = str(data.get("title") or "").strip()
        if not title:
            return error("Title cannot be empty.")
        note.title = title[:MAX_TITLE]

    if "content_delta" in data:
        raw = data.get("content_delta")
        if raw in (None, ""):
            note.content_delta = None
        else:
            try:
                parsed = json.loads(raw) if isinstance(raw, str) else raw
            except ValueError:
                return error("content_delta must be valid JSON.")
            if not isinstance(parsed, (list, dict)):
                return error("content_delta must be a Quill Delta.")
            note.content_delta = json.dumps(parsed)
            if data.get("content") is None:
                note.content = _delta_to_text(parsed)

    if data.get("content") is not None:
        note.content = str(data["content"])

    if "is_favorite" in data:
        note.is_favorite = bool(data.get("is_favorite"))

    if "subject_id" in data:
        subject_id = data.get("subject_id")
        if subject_id in (None, ""):
            note.subject_id = None
        else:
            try:
                subject = db.session.get(Subject, int(subject_id))
            except (TypeError, ValueError):
                subject = None
            if subject is None or subject.user_id != user.id:
                return error("Subject not found.", 404)
            note.subject_id = subject.id
    return None


@bp.get("/notes")
@token_required
def list_notes(current_user: User):
    """List the user's notes, most recently edited first.

    Optional query params: ``search``, ``subject_id`` (an id or ``none``),
    ``favorite=1``.
    """
    query = Note.query.filter_by(user_id=current_user.id)

    search = request.args.get("search", "").strip()
    if search:
        pattern = f"%{search}%"
        query = query.filter(db.or_(Note.title.ilike(pattern), Note.content.ilike(pattern)))

    subject = request.args.get("subject_id", "").strip()
    if subject == "none":
        query = query.filter(Note.subject_id.is_(None))
    elif subject.isdigit():
        query = query.filter(Note.subject_id == int(subject))

    if request.args.get("favorite") in ("1", "true"):
        query = query.filter(Note.is_favorite.is_(True))

    notes = query.order_by(Note.updated_at.desc()).all()
    return {"notes": [n.to_dict() for n in notes]}


@bp.get("/notes/<int:note_id>")
@token_required
def get_note(current_user: User, note_id: int):
    note, err = owned_note_or_error(current_user, note_id)
    return err or note.to_dict()


@bp.post("/notes")
@token_required
def create_note(current_user: User):
    """Create a note from JSON. Attachments are uploaded afterwards via
    ``POST /notes/<id>/files`` (one request per file keeps each request under
    the hosting provider's body-size limit)."""
    data = json_body()
    if not str(data.get("title") or "").strip():
        return error("Title is required.")

    note = Note(user_id=current_user.id, title="", content="")
    err = _apply_fields(note, data, current_user)
    if err:
        return err
    db.session.add(note)
    db.session.commit()
    return note.to_dict(), 201


@bp.route("/notes/<int:note_id>", methods=["PUT", "PATCH"])
@token_required
def update_note(current_user: User, note_id: int):
    note, err = owned_note_or_error(current_user, note_id)
    if err:
        return err

    data = json_body()
    if not data:
        return error("Nothing to update.")

    # Toggling a favourite shouldn't bump the note to the top of "recent".
    content_changed = bool({"title", "content", "content_delta", "subject_id"} & data.keys())

    err = _apply_fields(note, data, current_user)
    if err:
        db.session.rollback()
        return err

    if content_changed:
        note.updated_at = utcnow()
    db.session.commit()
    return note.to_dict()


@bp.delete("/notes/<int:note_id>")
@token_required
def delete_note(current_user: User, note_id: int):
    note, err = owned_note_or_error(current_user, note_id)
    if err:
        return err
    db.session.delete(note)  # files and share records cascade
    db.session.commit()
    return {"message": "Note deleted."}


@bp.post("/notes/<int:note_id>/copy")
@token_required
def copy_note(current_user: User, note_id: int):
    """Copy a note (owned or shared with the user) into the user's notes.

    Attachments are duplicated, so the copy keeps working even if the
    original owner later deletes their note.
    """
    source = db.session.get(Note, note_id)
    if source is None:
        return error("Note not found.", 404)
    if not can_read_note(current_user, source):
        return error("You don't have access to this note.", 403)

    own = source.user_id == current_user.id
    copy = Note(
        user_id=current_user.id,
        title=(f"{source.title} (copy)" if own else source.title)[:MAX_TITLE],
        content=source.content,
        content_delta=source.content_delta,
        subject_id=source.subject_id if own else None,
    )
    db.session.add(copy)
    db.session.flush()

    for f in source.files:
        db.session.add(
            File(
                note_id=copy.id,
                original_name=f.original_name,
                mime_type=f.mime_type,
                file_type=f.file_type,
                size=f.size,
                data=f.data,
            )
        )
    db.session.commit()
    return copy.to_dict(), 201
