from datetime import datetime, timezone

from app import db


def utcnow() -> datetime:
    return datetime.now(timezone.utc)


def iso(dt: datetime | None) -> str | None:
    """Serialise a timestamp as ISO-8601 UTC with a trailing ``Z``.

    SQLite drops tzinfo, so naive values are treated as UTC. The explicit
    ``Z`` lets clients convert to local time correctly.
    """
    if dt is None:
        return None
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(timezone.utc).isoformat().replace("+00:00", "Z")


class User(db.Model):
    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    email = db.Column(db.String(255), unique=True, nullable=False, index=True)
    display_name = db.Column(db.String(80), nullable=True)
    password_hash = db.Column(db.String(255), nullable=False)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    notes = db.relationship("Note", back_populates="author", cascade="all, delete-orphan")
    subjects = db.relationship("Subject", back_populates="owner", cascade="all, delete-orphan")

    @property
    def name(self) -> str:
        return self.display_name or self.email.split("@")[0]

    def to_dict(self):
        return {
            "id": self.id,
            "email": self.email,
            "display_name": self.name,
            "created_at": iso(self.created_at),
        }


class Subject(db.Model):
    """A colour-coded notebook that groups a user's notes (e.g. "HCI", "OS")."""

    __tablename__ = "subjects"
    __table_args__ = (db.UniqueConstraint("user_id", "name", name="uq_subject_user_name"),)

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    name = db.Column(db.String(60), nullable=False)
    color = db.Column(db.String(9), nullable=False, default="#8B5CF6")
    icon = db.Column(db.String(32), nullable=False, default="book")
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    owner = db.relationship("User", back_populates="subjects")
    notes = db.relationship("Note", back_populates="subject")

    def to_dict(self, note_count: int | None = None):
        return {
            "id": self.id,
            "name": self.name,
            "color": self.color,
            "icon": self.icon,
            "note_count": note_count if note_count is not None else len(self.notes),
            "created_at": iso(self.created_at),
        }


class Note(db.Model):
    __tablename__ = "notes"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    subject_id = db.Column(db.Integer, db.ForeignKey("subjects.id", ondelete="SET NULL"), nullable=True, index=True)
    title = db.Column(db.String(255), nullable=False)
    # Plain-text version of the note: used for search, previews and read-aloud.
    content = db.Column(db.Text, nullable=False, default="")
    # Rich-text document (Quill Delta JSON). NULL for legacy plain-text notes.
    content_delta = db.Column(db.Text, nullable=True)
    is_favorite = db.Column(db.Boolean, nullable=False, default=False)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)
    # Set explicitly by the API so that e.g. starring a note doesn't count as an edit.
    updated_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    author = db.relationship("User", back_populates="notes")
    subject = db.relationship("Subject", back_populates="notes")
    files = db.relationship(
        "File", back_populates="note", cascade="all, delete-orphan", order_by="File.id"
    )
    # Deleting a note removes its share records too (previously this crashed
    # with a NOT NULL violation on shared_notes.note_id).
    shares = db.relationship("SharedNote", back_populates="note", cascade="all, delete-orphan")

    def to_dict(self, include_files: bool = True):
        data = {
            "id": self.id,
            "user_id": self.user_id,
            "subject_id": self.subject_id,
            "title": self.title,
            "content": self.content or "",
            "content_delta": self.content_delta,
            "is_favorite": bool(self.is_favorite),
            "share_count": len(self.shares),
            "created_at": iso(self.created_at),
            "updated_at": iso(self.updated_at),
        }
        if include_files:
            data["files"] = [f.to_dict() for f in self.files]
        return data


class File(db.Model):
    """An attachment (image or PDF).

    The bytes live in the database rather than on disk: serverless hosts such
    as Vercel have no persistent filesystem.
    """

    __tablename__ = "files"

    id = db.Column(db.Integer, primary_key=True)
    note_id = db.Column(db.Integer, db.ForeignKey("notes.id", ondelete="CASCADE"), nullable=False, index=True)
    original_name = db.Column(db.String(255), nullable=False)
    mime_type = db.Column(db.String(100), nullable=False)
    file_type = db.Column(db.String(10), nullable=False)  # 'image' | 'pdf'
    size = db.Column(db.Integer, nullable=False)
    data = db.deferred(db.Column(db.LargeBinary, nullable=False))
    uploaded_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    note = db.relationship("Note", back_populates="files")

    def to_dict(self):
        return {
            "id": self.id,
            "note_id": self.note_id,
            "name": self.original_name,
            "mime_type": self.mime_type,
            "file_type": self.file_type,
            "size": self.size,
            "url": f"/api/files/{self.id}",
            "uploaded_at": iso(self.uploaded_at),
        }


class SharedNote(db.Model):
    __tablename__ = "shared_notes"
    __table_args__ = (
        db.UniqueConstraint("note_id", "shared_with_user_id", name="uq_share_note_recipient"),
    )

    id = db.Column(db.Integer, primary_key=True)
    note_id = db.Column(db.Integer, db.ForeignKey("notes.id", ondelete="CASCADE"), nullable=False, index=True)
    shared_by_user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False)
    shared_with_user_id = db.Column(db.Integer, db.ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True)
    created_at = db.Column(db.DateTime, nullable=False, default=utcnow)

    note = db.relationship("Note", back_populates="shares")
    shared_by = db.relationship("User", foreign_keys=[shared_by_user_id])
    shared_with = db.relationship("User", foreign_keys=[shared_with_user_id])
