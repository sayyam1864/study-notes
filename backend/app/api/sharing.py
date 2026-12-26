from app import db
from app.api import bp
from app.api.helpers import EMAIL_RE, error, json_body, owned_note_or_error, token_required
from app.models import SharedNote, User, iso


def _shared_note_dict(share: SharedNote) -> dict:
    note = share.note
    data = note.to_dict()
    # Owner-only fields don't make sense for the recipient.
    for key in ("is_favorite", "subject_id", "share_count"):
        data.pop(key, None)
    data.update(
        {
            "shared_by": {"email": share.shared_by.email, "display_name": share.shared_by.name},
            "shared_at": iso(share.created_at),
        }
    )
    return data


@bp.post("/notes/<int:note_id>/share")
@token_required
def share_note(current_user: User, note_id: int):
    """Share a note with registered users.

    Body: ``{"emails": ["a@x.com", ...]}`` (``recipient_emails`` also accepted).
    Nothing is shared if any address is invalid or unknown, so the user can
    fix the list and retry.
    """
    note, err = owned_note_or_error(current_user, note_id)
    if err:
        return err

    data = json_body()
    raw = data.get("emails", data.get("recipient_emails"))
    if isinstance(raw, str):
        raw = raw.split(",")
    if not isinstance(raw, list):
        return error("Provide a list of email addresses.")

    emails = sorted({str(e).strip().lower() for e in raw if str(e).strip()})
    if not emails:
        return error("Enter at least one email address.")

    invalid = [e for e in emails if not EMAIL_RE.match(e)]
    if invalid:
        return error(f"Invalid email address: {', '.join(invalid)}")
    if current_user.email in emails:
        return error("You can't share a note with yourself.")

    users = User.query.filter(User.email.in_(emails)).all()
    found = {u.email: u for u in users}
    missing = [e for e in emails if e not in found]
    if missing:
        return error(f"No account found for: {', '.join(missing)}", 404)

    added = 0
    for user in users:
        exists = SharedNote.query.filter_by(note_id=note.id, shared_with_user_id=user.id).first()
        if not exists:
            db.session.add(
                SharedNote(note_id=note.id, shared_by_user_id=current_user.id, shared_with_user_id=user.id)
            )
            added += 1
    db.session.commit()
    return {
        "message": "Note shared." if added else "Already shared with everyone listed.",
        "shared_count": added,
        "recipients": [_recipient(s) for s in note.shares],
    }


def _recipient(share: SharedNote) -> dict:
    return {
        "user_id": share.shared_with_user_id,
        "email": share.shared_with.email,
        "display_name": share.shared_with.name,
        "shared_at": iso(share.created_at),
    }


@bp.get("/notes/<int:note_id>/shares")
@token_required
def list_shares(current_user: User, note_id: int):
    note, err = owned_note_or_error(current_user, note_id)
    if err:
        return err
    return {"recipients": [_recipient(s) for s in note.shares]}


@bp.delete("/notes/<int:note_id>/shares/<int:user_id>")
@token_required
def revoke_share(current_user: User, note_id: int, user_id: int):
    note, err = owned_note_or_error(current_user, note_id)
    if err:
        return err
    share = SharedNote.query.filter_by(note_id=note.id, shared_with_user_id=user_id).first()
    if share is None:
        return error("This note isn't shared with that person.", 404)
    db.session.delete(share)
    db.session.commit()
    return {"message": "Access removed."}


@bp.get("/shared-notes")
@token_required
def list_shared_with_me(current_user: User):
    shares = (
        SharedNote.query.filter_by(shared_with_user_id=current_user.id)
        .order_by(SharedNote.created_at.desc())
        .all()
    )
    return {"notes": [_shared_note_dict(s) for s in shares]}


@bp.get("/shared-notes/<int:note_id>")
@token_required
def get_shared_with_me(current_user: User, note_id: int):
    share = SharedNote.query.filter_by(note_id=note_id, shared_with_user_id=current_user.id).first()
    if share is None:
        return error("This note isn't shared with you.", 404)
    return _shared_note_dict(share)


@bp.delete("/shared-notes/<int:note_id>")
@token_required
def leave_shared_note(current_user: User, note_id: int):
    """Remove a note from the current user's "Shared with me" list."""
    share = SharedNote.query.filter_by(note_id=note_id, shared_with_user_id=current_user.id).first()
    if share is None:
        return error("This note isn't shared with you.", 404)
    db.session.delete(share)
    db.session.commit()
    return {"message": "Removed from your shared notes."}

