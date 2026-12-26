import os

from flask import Response, current_app, request
from werkzeug.utils import secure_filename

from app import db
from app.api import bp
from app.api.helpers import can_read_note, error, owned_note_or_error, token_required
from app.models import File, Note, User

# Detect the real type from the file's first bytes instead of trusting the
# browser: web uploads often arrive as application/octet-stream, which used to
# get every image mislabelled as a PDF.
_SIGNATURES = [
    (b"\x89PNG\r\n\x1a\n", "image/png", "image"),
    (b"\xff\xd8\xff", "image/jpeg", "image"),
    (b"GIF87a", "image/gif", "image"),
    (b"GIF89a", "image/gif", "image"),
    (b"%PDF", "application/pdf", "pdf"),
]


def _sniff(data: bytes):
    for magic, mime, kind in _SIGNATURES:
        if data.startswith(magic):
            return mime, kind
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp", "image"
    return None, None


@bp.post("/notes/<int:note_id>/files")
@token_required
def upload_file(current_user: User, note_id: int):
    """Attach one file (multipart field ``file``) to a note the user owns."""
    note, err = owned_note_or_error(current_user, note_id)
    if err:
        return err

    upload = request.files.get("file")
    if upload is None or not upload.filename:
        return error("Choose a file to upload.")

    limit = current_app.config["MAX_FILES_PER_NOTE"]
    if len(note.files) >= limit:
        return error(f"A note can have at most {limit} attachments.")

    data = upload.read()
    max_bytes = int(current_app.config["MAX_UPLOAD_MB"] * 1024 * 1024)
    if not data:
        return error("The file is empty.")
    if len(data) > max_bytes:
        return error(f"File is too large. The limit is {current_app.config['MAX_UPLOAD_MB']:g} MB.", 413)

    mime, kind = _sniff(data)
    if mime is None:
        return error("Unsupported file type. Upload a JPG, PNG, GIF, WebP image or a PDF.")

    name = secure_filename(upload.filename) or f"attachment-{note.id}"
    # Make sure the extension matches the detected type.
    ext = {"image/png": ".png", "image/jpeg": ".jpg", "image/gif": ".gif",
           "image/webp": ".webp", "application/pdf": ".pdf"}[mime]
    base, current_ext = os.path.splitext(name)
    if current_ext.lower() not in (ext, ".jpeg" if ext == ".jpg" else ext):
        name = (base or "attachment") + ext

    record = File(note_id=note.id, original_name=name, mime_type=mime, file_type=kind, size=len(data), data=data)
    db.session.add(record)
    db.session.commit()
    return record.to_dict(), 201


@bp.get("/files/<int:file_id>")
@token_required
def download_file(current_user: User, file_id: int):
    """Stream an attachment to its owner or anyone the note is shared with.

    ``?download=1`` asks the browser to save it instead of displaying it.
    """
    record = db.session.get(File, file_id)
    if record is None:
        return error("File not found.", 404)
    note = db.session.get(Note, record.note_id)
    if note is None or not can_read_note(current_user, note):
        return error("You don't have access to this file.", 403)

    disposition = "attachment" if request.args.get("download") in ("1", "true") else "inline"
    return Response(
        record.data,
        mimetype=record.mime_type,
        headers={
            "Content-Disposition": f'{disposition}; filename="{record.original_name}"',
            "Cache-Control": "private, max-age=3600",
        },
    )


@bp.delete("/files/<int:file_id>")
@token_required
def delete_file(current_user: User, file_id: int):
    record = db.session.get(File, file_id)
    if record is None:
        return error("File not found.", 404)
    note, err = owned_note_or_error(current_user, record.note_id)
    if err:
        return err
    db.session.delete(record)
    db.session.commit()
    return {"message": "Attachment removed."}
