from datetime import datetime, timezone
from app import db


class User(db.Model):
    """Registered application users."""

    __tablename__ = "users"

    id = db.Column(db.Integer, primary_key=True)
    email = db.Column(db.String(255), unique=True, nullable=False)
    password_hash = db.Column(db.String(255), nullable=False)
    created_at = db.Column(
        db.DateTime, nullable=False, default=lambda: datetime.now(timezone.utc)
    )

    # Relationships
    notes = db.relationship("Note", backref="author", lazy=True, cascade="all, delete-orphan")

    def to_dict(self):
        return {
            "id": self.id,
            "email": self.email,
            "created_at": self.created_at.isoformat(),
        }

    def __repr__(self):
        return f"<User {self.email}>"


class Note(db.Model):
    """A study note belonging to a user."""

    __tablename__ = "notes"

    id = db.Column(db.Integer, primary_key=True)
    user_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)
    title = db.Column(db.String(255), nullable=False)
    content = db.Column(db.Text, nullable=True)
    created_at = db.Column(
        db.DateTime, nullable=False, default=lambda: datetime.now(timezone.utc)
    )
    updated_at = db.Column(
        db.DateTime,
        nullable=False,
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
    )

    # Relationships
    files = db.relationship("File", backref="note", lazy=True, cascade="all, delete-orphan")

    def to_dict(self):
        return {
            "id": self.id,
            "user_id": self.user_id,
            "title": self.title,
            "content": self.content,
            "created_at": self.created_at.isoformat(),
            "updated_at": self.updated_at.isoformat(),
        }

    def __repr__(self):
        return f"<Note {self.title!r}>"


class File(db.Model):
    """A file (image or PDF) attached to a note."""

    __tablename__ = "files"

    FILE_TYPES = ("image", "pdf")

    id = db.Column(db.Integer, primary_key=True)
    note_id = db.Column(db.Integer, db.ForeignKey("notes.id"), nullable=False)
    file_path = db.Column(db.String(512), nullable=False)
    file_type = db.Column(db.String(10), nullable=False)  # 'image' or 'pdf'
    uploaded_at = db.Column(
        db.DateTime, nullable=False, default=lambda: datetime.now(timezone.utc)
    )

    def to_dict(self):
        return {
            "id": self.id,
            "note_id": self.note_id,
            "file_path": self.file_path,
            "file_type": self.file_type,
            "uploaded_at": self.uploaded_at.isoformat(),
        }

    def __repr__(self):
        return f"<File {self.file_path!r}>"


class SharedNote(db.Model):
    """A note shared from one user to another."""

    __tablename__ = "shared_notes"

    id = db.Column(db.Integer, primary_key=True)
    note_id = db.Column(db.Integer, db.ForeignKey("notes.id"), nullable=False)
    shared_by_user_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)
    shared_with_user_id = db.Column(db.Integer, db.ForeignKey("users.id"), nullable=False)
    created_at = db.Column(
        db.DateTime, nullable=False, default=lambda: datetime.now(timezone.utc)
    )

    # Relationships
    note = db.relationship("Note", backref="shared_with", lazy=True)
    shared_by = db.relationship("User", foreign_keys=[shared_by_user_id], backref="shared_notes_sent", lazy=True)
    shared_with = db.relationship("User", foreign_keys=[shared_with_user_id], backref="shared_notes_received", lazy=True)

    def to_dict(self):
        return {
            "id": self.id,
            "note_id": self.note_id,
            "shared_by_user_id": self.shared_by_user_id,
            "shared_with_user_id": self.shared_with_user_id,
            "created_at": self.created_at.isoformat(),
        }

    def __repr__(self):
        return f"<SharedNote {self.note_id} from {self.shared_by_user_id} to {self.shared_with_user_id}>"
