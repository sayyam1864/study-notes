import os
import uuid
from datetime import datetime, timezone, timedelta
from functools import wraps

import jwt
from flask import Blueprint, request, jsonify, current_app, send_from_directory
from werkzeug.security import generate_password_hash, check_password_hash
from werkzeug.utils import secure_filename

from app import db
from app.models import User, Note, File, SharedNote

bp = Blueprint("main", __name__)


# ─────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────

def _err(message, status=400):
    return jsonify({"error": message}), status


def _ok(data, status=200):
    return jsonify(data), status


# Allowed MIME-type → file_type mapping
_ALLOWED_MIME = {
    "image/jpeg": "image",
    "image/png": "image",
    "image/gif": "image",
    "image/webp": "image",
    "application/pdf": "pdf",
    "application/octet-stream": "pdf",  # Allow octet-stream (for web browsers that send PDFs as this)
}


def _save_upload(file_storage):
    """Persist an uploaded FileStorage to the uploads folder.

    Returns (relative_path, file_type) or raises ValueError on bad mime.
    """
    mime = file_storage.content_type or ""
    filename = secure_filename(file_storage.filename or "")
    file_type = _ALLOWED_MIME.get(mime)
    
    # If MIME is octet-stream, check filename extension to see if it's PDF
    if not file_type and mime == "application/octet-stream":
        ext = os.path.splitext(filename)[1].lower()
        if ext == ".pdf":
            file_type = "pdf"
    
    if not file_type:
        raise ValueError(f"Unsupported file type '{mime}'. Allowed: jpeg, png, gif, webp, pdf.")

    upload_dir = current_app.config["UPLOAD_FOLDER"]
    os.makedirs(upload_dir, exist_ok=True)

    ext = os.path.splitext(filename)[1] or (".pdf" if file_type == "pdf" else ".bin")
    unique_name = f"{uuid.uuid4().hex}{ext}"
    abs_path = os.path.join(upload_dir, unique_name)
    file_storage.save(abs_path)

    # Store a relative path so the app stays portable
    return os.path.join("uploads", unique_name), file_type


def _generate_token(user_id: int) -> str:
    """Create a signed JWT containing the user_id."""
    payload = {
        "user_id": user_id,
        "iat": datetime.now(timezone.utc),
        "exp": datetime.now(timezone.utc)
        + timedelta(hours=current_app.config["JWT_EXPIRY_HOURS"]),
    }
    return jwt.encode(
        payload,
        current_app.config["JWT_SECRET_KEY"],
        algorithm="HS256",
    )


# ─────────────────────────────────────────────
# JWT Middleware  (use as a decorator)
# ─────────────────────────────────────────────

def token_required(f):
    """Decorator that validates Bearer JWT and injects `current_user`.

    Usage::

        @bp.route("/protected")
        @token_required
        def protected(current_user):
            return _ok({"user_id": current_user.id})
    """
    @wraps(f)
    def decorated(*args, **kwargs):
        auth_header = request.headers.get("Authorization", "")
        if not auth_header.startswith("Bearer "):
            return _err("Missing or malformed Authorization header.", 401)

        token = auth_header.split(" ", 1)[1].strip()
        try:
            payload = jwt.decode(
                token,
                current_app.config["JWT_SECRET_KEY"],
                algorithms=["HS256"],
            )
        except jwt.ExpiredSignatureError:
            return _err("Token has expired.", 401)
        except jwt.InvalidTokenError:
            return _err("Invalid token.", 401)

        current_user = User.query.get(payload["user_id"])
        if not current_user:
            return _err("User not found.", 401)

        return f(current_user, *args, **kwargs)

    return decorated


# ─────────────────────────────────────────────
# Auth Routes
# ─────────────────────────────────────────────

@bp.route("/auth/signup", methods=["POST"])
def signup():
    """Register a new user and return a JWT.

    Body JSON: { "email": str, "password": str }
    Response: { "token": str, "user_id": int }
    """
    data = request.get_json(silent=True)
    if not data:
        return _err("Request body must be JSON.")

    email = data.get("email", "").strip().lower()
    password = data.get("password", "")

    if not email or not password:
        return _err("Email and password are required.")
    if len(password) < 6:
        return _err("Password must be at least 6 characters.")

    if User.query.filter_by(email=email).first():
        return _err("Email is already registered.", 409)

    user = User(
        email=email,
        password_hash=generate_password_hash(password),
    )
    db.session.add(user)
    db.session.commit()

    token = _generate_token(user.id)
    return _ok({"token": token, "user_id": user.id}, 201)


@bp.route("/auth/login", methods=["POST"])
def login():
    """Authenticate a user and return a JWT.

    Body JSON: { "email": str, "password": str }
    Response: { "token": str, "user_id": int }
    """
    data = request.get_json(silent=True)
    if not data:
        return _err("Request body must be JSON.")

    email = data.get("email", "").strip().lower()
    password = data.get("password", "")

    if not email or not password:
        return _err("Email and password are required.")

    user = User.query.filter_by(email=email).first()
    if not user or not check_password_hash(user.password_hash, password):
        return _err("Invalid email or password.", 401)

    token = _generate_token(user.id)
    return _ok({"token": token, "user_id": user.id})


# ─────────────────────────────────────────────
# Notes Routes  (all require JWT)
# ─────────────────────────────────────────────

@bp.route("/notes", methods=["GET"])
@token_required
def get_notes(current_user):
    """List notes for the authenticated user.

    Query param: ?search=<keyword>  (optional, case-insensitive title/content match)
    Response: { "notes": [ {id, title, content, files[], created_at, updated_at} ] }
    """
    search = request.args.get("search", "").strip()

    query = Note.query.filter_by(user_id=current_user.id)

    if search:
        pattern = f"%{search}%"
        query = query.filter(
            db.or_(
                Note.title.ilike(pattern),
                Note.content.ilike(pattern),
            )
        )

    notes = query.order_by(Note.updated_at.desc()).all()

    result = []
    for note in notes:
        d = note.to_dict()
        d["files"] = [f.to_dict() for f in note.files]
        result.append(d)

    return _ok({"notes": result})


@bp.route("/notes/<int:note_id>", methods=["GET"])
@token_required
def get_note(current_user, note_id):
    """Get a single note (with files). Only the owner can access it."""
    note = Note.query.get(note_id)
    if not note:
        return _err("Note not found.", 404)
    if note.user_id != current_user.id:
        return _err("Access denied.", 403)

    data = note.to_dict()
    data["files"] = [f.to_dict() for f in note.files]
    return _ok(data)


@bp.route("/notes", methods=["POST"])
@token_required
def create_note(current_user):
    """Create a new note, optionally with file attachments.

    Accepts **multipart/form-data** (when attaching files) or JSON.

    Form / JSON fields:
      - title   (required)
      - content (optional)
      - files   (optional, multipart field; multiple files allowed,
                 image/jpeg, image/png, image/gif, image/webp, or application/pdf)
      - file    (optional, single file for backward compatibility)

    Response: { "note_id": int, "note": {...}, "files": [...] }
    """
    # Support both multipart form-data (with files) and plain JSON
    if request.content_type and "multipart/form-data" in request.content_type:
        title = (request.form.get("title") or "").strip()
        content = request.form.get("content", "")
        uploaded_files = request.files.getlist("files")  # get multiple files
        # Also check for single "file" for backward compatibility
        if not uploaded_files:
            single_file = request.files.get("file")
            if single_file and single_file.filename:
                uploaded_files = [single_file]
    else:
        data = request.get_json(silent=True)
        if not data:
            return _err("Request body must be JSON or multipart/form-data.")
        title = (data.get("title") or "").strip()
        content = data.get("content", "")
        uploaded_files = []

    if not title:
        return _err("title is required.")

    # --- persist note ---
    note = Note(user_id=current_user.id, title=title, content=content)
    db.session.add(note)
    db.session.flush()  # get note.id before committing

    # --- persist files (if provided) ---
    file_records = []
    for uploaded_file in uploaded_files:
        if uploaded_file and uploaded_file.filename:
            try:
                rel_path, file_type = _save_upload(uploaded_file)
            except ValueError as exc:
                db.session.rollback()
                return _err(str(exc))

            file_record = File(note_id=note.id, file_path=rel_path, file_type=file_type)
            db.session.add(file_record)
            file_records.append(file_record)

    db.session.commit()

    return _ok(
        {
            "note_id": note.id,
            "note": note.to_dict(),
            "files": [f.to_dict() for f in file_records],
        },
        201,
    )


@bp.route("/notes/<int:note_id>", methods=["PUT"])
@token_required
def update_note(current_user, note_id):
    """Update title and/or content of a note the authenticated user owns.

    Body JSON: { "title": str (optional), "content": str (optional) }
    Response: updated note dict
    """
    note = Note.query.get(note_id)
    if not note:
        return _err("Note not found.", 404)
    if note.user_id != current_user.id:
        return _err("Access denied.", 403)

    data = request.get_json(silent=True)
    if not data:
        return _err("Request body must be JSON.")

    if "title" in data:
        title = (data["title"] or "").strip()
        if not title:
            return _err("title cannot be empty.")
        note.title = title

    if "content" in data:
        note.content = data["content"]

    note.updated_at = datetime.now(timezone.utc)
    db.session.commit()
    return _ok(note.to_dict())


@bp.route("/notes/<int:note_id>", methods=["DELETE"])
@token_required
def delete_note(current_user, note_id):
    """Delete a note, its DB file records, and the physical files on disk."""
    note = Note.query.get(note_id)
    if not note:
        return _err("Note not found.", 404)
    if note.user_id != current_user.id:
        return _err("Access denied.", 403)

    # Remove physical files first
    base_dir = os.path.join(current_app.root_path, "..")
    for f in note.files:
        abs_path = os.path.join(base_dir, f.file_path)
        try:
            if os.path.isfile(abs_path):
                os.remove(abs_path)
        except OSError:
            pass  # log in production; don't block the delete

    db.session.delete(note)
    db.session.commit()
    return _ok({"message": "Note deleted successfully."})


# ─────────────────────────────────────────────
# Files Routes  (all require JWT)
# ─────────────────────────────────────────────

@bp.route("/notes/<int:note_id>/files", methods=["POST"])
@token_required
def add_file(current_user, note_id):
    """Upload and attach a file to an existing note.

    Accepts multipart/form-data with a 'file' field.
    Allowed types: jpeg, png, gif, webp, pdf.
    """
    note = Note.query.get(note_id)
    if not note:
        return _err("Note not found.", 404)
    if note.user_id != current_user.id:
        return _err("Access denied.", 403)

    uploaded_file = request.files.get("file")
    if not uploaded_file or not uploaded_file.filename:
        return _err("A 'file' field is required in the multipart body.")

    try:
        rel_path, file_type = _save_upload(uploaded_file)
    except ValueError as exc:
        return _err(str(exc))

    f = File(note_id=note_id, file_path=rel_path, file_type=file_type)
    db.session.add(f)
    db.session.commit()
    return _ok(f.to_dict(), 201)


@bp.route("/files/<int:file_id>", methods=["DELETE"])
@token_required
def delete_file(current_user, file_id):
    """Remove a file record and its physical file. Only the note owner can delete."""
    f = File.query.get(file_id)
    if not f:
        return _err("File not found.", 404)

    note = Note.query.get(f.note_id)
    if not note or note.user_id != current_user.id:
        return _err("Access denied.", 403)

    # Remove physical file
    base_dir = os.path.join(current_app.root_path, "..")
    abs_path = os.path.join(base_dir, f.file_path)
    try:
        if os.path.isfile(abs_path):
            os.remove(abs_path)
    except OSError:
        pass

    db.session.delete(f)
    db.session.commit()
    return _ok({"message": "File deleted successfully."})


# ─────────────────────────────────────────────
# Shared Notes Routes
# ─────────────────────────────────────────────

@bp.route("/notes/<int:note_id>/share", methods=["POST"])
@token_required
def share_note(current_user, note_id):
    """Share a note with one or more users by email."""
    note = Note.query.get(note_id)
    if not note:
        return _err("Note not found.", 404)
    if note.user_id != current_user.id:
        return _err("Access denied.", 403)
    
    data = request.get_json(silent=True)
    if not data or "recipient_emails" not in data:
        return _err("recipient_emails is required.")
    
    recipient_emails = data["recipient_emails"]
    shared_count = 0
    
    for email in recipient_emails:
        email = email.strip().lower()
        recipient = User.query.filter_by(email=email).first()
        if not recipient:
            return _err(f"Email {email} not registered.", 404)
        
        # Check if already shared
        existing = SharedNote.query.filter_by(
            note_id=note_id,
            shared_by_user_id=current_user.id,
            shared_with_user_id=recipient.id
        ).first()
        if not existing:
            shared_note = SharedNote(
                note_id=note_id,
                shared_by_user_id=current_user.id,
                shared_with_user_id=recipient.id
            )
            db.session.add(shared_note)
            shared_count += 1
    
    db.session.commit()
    return _ok({"message": "Note shared successfully", "shared_count": shared_count})


@bp.route("/shared-notes", methods=["GET"])
@token_required
def get_shared_notes(current_user):
    """Get all notes shared with the current user."""
    shared_notes = SharedNote.query.filter_by(shared_with_user_id=current_user.id).all()
    
    result = []
    for shared_note in shared_notes:
        note = shared_note.note
        shared_by = shared_note.shared_by
        result.append({
            "id": note.id,
            "title": note.title,
            "content": note.content,
            "shared_by_email": shared_by.email,
            "shared_at": shared_note.created_at.isoformat(),
            "files": [f.to_dict() for f in note.files],
        })
    
    return _ok({"notes": result})


@bp.route("/notes/<int:note_id>/copy", methods=["POST"])
@token_required
def copy_note(current_user, note_id):
    """Copy a note to the current user's notes (requires that the note is shared with them or they own it)."""
    # Find the note: if it's shared with user OR user owns it
    note = Note.query.get(note_id)
    if not note:
        return _err("Note not found.", 404)
    
    # Check access: user owns it OR it's shared with them
    has_access = (
        note.user_id == current_user.id or 
        SharedNote.query.filter_by(
            note_id=note_id,
            shared_with_user_id=current_user.id
        ).first() is not None
    )
    
    if not has_access:
        return _err("Access denied.", 403)
    
    # Create copy
    copied_note = Note(
        user_id=current_user.id,
        title=f"{note.title} (Copy)",
        content=note.content
    )
    db.session.add(copied_note)
    db.session.flush()
    
    # Copy all files
    for file in note.files:
        copied_file = File(
            note_id=copied_note.id,
            file_path=file.file_path,
            file_type=file.file_type
        )
        db.session.add(copied_file)
    
    db.session.commit()
    return _ok({"message": "Note copied successfully", "note_id": copied_note.id, "note": copied_note.to_dict()})
