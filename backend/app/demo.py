"""Public demo accounts and their sample content.

Demo logins (password for both: demo1234):
    student@demo.app   - owns notes and subjects
    teacher@demo.app   - shares a note with the student

``reset_demo_data()`` creates the accounts if they are missing and restores
their content to the original sample notes. It only ever touches these two
accounts, so it is safe to run against a database with real users (it backs
the daily ``/api/cron/reset-demo`` job and ``backend/seed_demo.py``).
"""

import json
import struct
import zlib
from datetime import timedelta

from werkzeug.security import check_password_hash, generate_password_hash

from app import db
from app.models import File, Note, SharedNote, Subject, User, utcnow

DEMO_PASSWORD = "demo1234"
STUDENT_EMAIL = "student@demo.app"
TEACHER_EMAIL = "teacher@demo.app"
DEMO_ACCOUNTS = {STUDENT_EMAIL: "Ayesha Khan", TEACHER_EMAIL: "Dr. Sara Malik"}


# ── Sample attachments, generated without any imaging library ─────────────────

def png(width=640, height=400, c1=(139, 92, 246), c2=(34, 211, 238)) -> bytes:
    """A small gradient PNG."""
    rows = []
    for y in range(height):
        row = bytearray([0])
        for x in range(width):
            t = (x / width + y / height) / 2
            row += bytes(int(a + (b - a) * t) for a, b in zip(c1, c2))
        rows.append(bytes(row))
    raw = zlib.compress(b"".join(rows), 9)

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header) + chunk(b"IDAT", raw) + chunk(b"IEND", b"")


def pdf(title: str) -> bytes:
    """A minimal one-page PDF."""
    text = f"BT /F1 24 Tf 72 720 Td ({title}) Tj ET".encode()
    objs = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
        b"<< /Length %d >>\nstream\n" % len(text) + text + b"\nendstream",
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    ]
    out, offsets = bytearray(b"%PDF-1.4\n"), []
    for i, body in enumerate(objs, 1):
        offsets.append(len(out))
        out += b"%d 0 obj\n" % i + body + b"\nendobj\n"
    xref = len(out)
    out += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1)
    out += b"".join(b"%010d 00000 n \n" % o for o in offsets)
    out += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, xref)
    return bytes(out)


# ── Quill Delta helpers ───────────────────────────────────────────────────────

def delta(*ops) -> str:
    return json.dumps(list(ops))


def t(text, **attrs):
    return {"insert": text, "attributes": attrs} if attrs else {"insert": text}


def nl(**attrs):
    return t("\n", **attrs)


def plain(delta_json: str) -> str:
    return "".join(op["insert"] for op in json.loads(delta_json) if isinstance(op.get("insert"), str)).strip()


# ── Reset ─────────────────────────────────────────────────────────────────────

def _demo_user(email: str, name: str) -> User:
    user = User.query.filter_by(email=email).first()
    if user is None:
        user = User(email=email, display_name=name, password_hash=generate_password_hash(DEMO_PASSWORD))
        db.session.add(user)
    else:
        # Visitors can rename the account; restore it.
        user.display_name = name
        if not check_password_hash(user.password_hash, DEMO_PASSWORD):
            user.password_hash = generate_password_hash(DEMO_PASSWORD)
    db.session.flush()
    return user


def _note(owner, title, content_delta, subject=None, favorite=False, days_ago=0, files=()):
    when = utcnow() - timedelta(days=days_ago, hours=days_ago * 3)
    note = Note(
        user_id=owner.id, title=title, content=plain(content_delta), content_delta=content_delta,
        subject_id=subject.id if subject else None, is_favorite=favorite, created_at=when, updated_at=when,
    )
    db.session.add(note)
    db.session.flush()
    for name, data, mime, kind in files:
        db.session.add(File(note_id=note.id, original_name=name, mime_type=mime, file_type=kind, size=len(data), data=data))
    return note


def reset_demo_data() -> dict:
    """Create the demo accounts if needed and restore their sample content."""
    users = {email: _demo_user(email, name) for email, name in DEMO_ACCOUNTS.items()}
    student, teacher = users[STUDENT_EMAIL], users[TEACHER_EMAIL]
    ids = [u.id for u in users.values()]

    # Clear what the demo accounts own (files and outgoing shares cascade with
    # their notes) and anything other users shared *to* them. Real users' own
    # notes, including copies they saved of demo notes, are left alone.
    SharedNote.query.filter(SharedNote.shared_with_user_id.in_(ids)).delete(synchronize_session=False)
    for note in Note.query.filter(Note.user_id.in_(ids)).all():
        db.session.delete(note)
    db.session.flush()
    Subject.query.filter(Subject.user_id.in_(ids)).delete(synchronize_session=False)
    db.session.flush()

    subjects = []
    for name, color, icon in [
        ("Human-Computer Interaction", "#8B5CF6", "design"),
        ("Operating Systems", "#06B6D4", "code"),
        ("Databases", "#F97316", "science"),
        ("Linear Algebra", "#22C55E", "math"),
    ]:
        subject = Subject(user_id=student.id, name=name, color=color, icon=icon)
        db.session.add(subject)
        subjects.append(subject)
    db.session.flush()
    hci, os_, dbs, la = subjects

    _note(student, "Nielsen's 10 usability heuristics", delta(
        t("Nielsen's heuristics"), nl(header=2),
        t("Broad rules of thumb for interaction design, not specific usability guidelines.", italic=True), nl(),
        t("Visibility of system status", bold=True), nl(list="ordered"),
        t("Match between system and the real world", bold=True), nl(list="ordered"),
        t("User control and freedom", bold=True), t(" (undo, redo, clear exits)"), nl(list="ordered"),
        t("Consistency and standards", bold=True), nl(list="ordered"),
        t("Error prevention", bold=True), nl(list="ordered"),
        t("Exam tip: ", bold=True, color="#22D3EE"), t("give a real-world example for each heuristic."), nl(blockquote=True),
    ), hci, favorite=True, days_ago=0, files=[("heuristics-diagram.png", png(), "image/png", "image")])

    _note(student, "Fitts's law & target acquisition", delta(
        t("Fitts's law"), nl(header=2),
        t("The time to move to a target depends on the "), t("distance", bold=True), t(" to it and its "),
        t("width", bold=True), t("."), nl(),
        t("MT = a + b · log2(2D / W)"), nl(**{"code-block": True}),
        t("Make primary buttons large"), nl(list="checked"),
        t("Put frequent actions near the cursor"), nl(list="checked"),
        t("Use screen edges and corners (infinite width)"), nl(list="unchecked"),
    ), hci, days_ago=2)

    _note(student, "Process scheduling algorithms", delta(
        t("CPU scheduling"), nl(header=2),
        t("FCFS: simple, but suffers from the convoy effect."), nl(list="bullet"),
        t("SJF: optimal average waiting time; needs burst estimates."), nl(list="bullet"),
        t("Round Robin: time quantum q; good response time."), nl(list="bullet"),
        t("Remember: ", bold=True), t("starvation", underline=True), t(" can happen with priority scheduling; fix it with aging."), nl(),
    ), os_, favorite=True, days_ago=1,
        files=[("lecture-5-slides.pdf", pdf("Lecture 5: CPU Scheduling"), "application/pdf", "pdf")])

    _note(student, "Deadlocks: the four Coffman conditions", delta(
        t("Mutual exclusion, hold and wait, no preemption, circular wait. Break any one to prevent deadlock."), nl(),
    ), os_, days_ago=6)

    _note(student, "Normalization cheat sheet", delta(
        t("Normal forms"), nl(header=2),
        t("1NF", bold=True), t(": atomic values, no repeating groups"), nl(list="bullet"),
        t("2NF", bold=True), t(": 1NF + no partial dependency on a composite key"), nl(list="bullet"),
        t("3NF", bold=True), t(": 2NF + no transitive dependencies"), nl(list="bullet"),
        t("BCNF", bold=True), t(": every determinant is a candidate key"), nl(list="bullet"),
    ), dbs, days_ago=3)

    _note(student, "Eigenvalues intuition", delta(
        t("An eigenvector keeps its direction under a linear transformation; the eigenvalue is how much it is stretched."), nl(),
        t("Av = λv", font="Merriweather", size="20"), nl(align="center"),
    ), la, days_ago=9)

    _note(student, "Project ideas for the semester", delta(
        t("Accessible note-taking app (this one!)"), nl(list="checked"),
        t("Campus navigation with AR"), nl(list="unchecked"),
        t("Voice-first quiz bot"), nl(list="unchecked"),
    ), None, days_ago=4)

    shared = _note(teacher, "Assignment 2: usability evaluation brief", delta(
        t("Assignment 2"), nl(header=2),
        t("Run a heuristic evaluation of a campus website with "), t("3 to 5 evaluators", bold=True), t("."), nl(),
        t("Submit a severity-rated findings table"), nl(list="ordered"),
        t("Include annotated screenshots"), nl(list="ordered"),
        t("Due: end of week 9", bold=True, color="#F43F5E"), nl(),
    ), None, days_ago=1,
        files=[("assignment-2-brief.pdf", pdf("Assignment 2 - Usability Evaluation"), "application/pdf", "pdf")])
    db.session.add(SharedNote(note_id=shared.id, shared_by_user_id=teacher.id, shared_with_user_id=student.id))

    db.session.commit()
    return {
        "accounts": list(DEMO_ACCOUNTS),
        "notes": Note.query.filter(Note.user_id.in_(ids)).count(),
        "subjects": Subject.query.filter(Subject.user_id.in_(ids)).count(),
    }
