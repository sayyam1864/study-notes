"""Load demo data so the app has something to show.

    python backend/seed_demo.py            # adds demo users if they don't exist
    python backend/seed_demo.py --reset    # wipes the database first (local only!)

Demo logins (password for both: demo1234):
    student@demo.app   - owns notes and subjects
    teacher@demo.app   - shares a note with the student
"""

import json
import os
import struct
import sys
import zlib
from datetime import timedelta

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from werkzeug.security import generate_password_hash  # noqa: E402

from app import create_app, db  # noqa: E402
from app.models import File, Note, SharedNote, Subject, User, utcnow  # noqa: E402

PASSWORD = "demo1234"


def png(width=640, height=400, c1=(139, 92, 246), c2=(34, 211, 238)) -> bytes:
    """A small gradient PNG, generated without any imaging library."""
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

    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)) + chunk(b"IDAT", raw) + chunk(b"IEND", b"")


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


def delta(*ops):
    return json.dumps(list(ops))


def t(text, **attrs):
    return {"insert": text, "attributes": attrs} if attrs else {"insert": text}


def nl(**attrs):
    return t("\n", **attrs)


def plain(delta_json: str) -> str:
    return "".join(op["insert"] for op in json.loads(delta_json) if isinstance(op.get("insert"), str)).strip()


def user(email, name):
    u = User.query.filter_by(email=email).first()
    if u:
        return u, False
    u = User(email=email, display_name=name, password_hash=generate_password_hash(PASSWORD))
    db.session.add(u)
    db.session.flush()
    return u, True


def note(owner, title, content_delta, subject=None, favorite=False, days_ago=0, files=()):
    when = utcnow() - timedelta(days=days_ago, hours=days_ago * 3)
    n = Note(
        user_id=owner.id, title=title, content=plain(content_delta), content_delta=content_delta,
        subject_id=subject.id if subject else None, is_favorite=favorite, created_at=when, updated_at=when,
    )
    db.session.add(n)
    db.session.flush()
    for name, data, mime, kind in files:
        db.session.add(File(note_id=n.id, original_name=name, mime_type=mime, file_type=kind, size=len(data), data=data))
    return n


def seed():
    student, created = user("student@demo.app", "Ayesha Khan")
    teacher, _ = user("teacher@demo.app", "Dr. Sara Malik")
    if not created:
        print("Demo data already present. Use --reset to recreate it.")
        return

    subjects = {}
    for name, color, icon in [
        ("Human-Computer Interaction", "#8B5CF6", "design"),
        ("Operating Systems", "#06B6D4", "code"),
        ("Databases", "#F97316", "science"),
        ("Linear Algebra", "#22C55E", "math"),
    ]:
        s = Subject(user_id=student.id, name=name, color=color, icon=icon)
        db.session.add(s)
        subjects[name] = s
    db.session.flush()
    hci, os_, dbs, la = subjects.values()

    note(student, "Nielsen's 10 usability heuristics", delta(
        t("Nielsen's heuristics"), nl(header=2),
        t("Broad rules of thumb for interaction design, not specific usability guidelines.", italic=True), nl(),
        t("Visibility of system status", bold=True), nl(list="ordered"),
        t("Match between system and the real world", bold=True), nl(list="ordered"),
        t("User control and freedom", bold=True), t(" (undo, redo, clear exits)"), nl(list="ordered"),
        t("Consistency and standards", bold=True), nl(list="ordered"),
        t("Error prevention", bold=True), nl(list="ordered"),
        t("Exam tip: ", bold=True, color="#22D3EE"), t("give a real-world example for each heuristic."), nl(blockquote=True),
    ), hci, favorite=True, days_ago=0, files=[("heuristics-diagram.png", png(), "image/png", "image")])

    note(student, "Fitts's law & target acquisition", delta(
        t("Fitts's law"), nl(header=2),
        t("The time to move to a target depends on the "), t("distance", bold=True), t(" to it and its "), t("width", bold=True), t("."), nl(),
        t("MT = a + b · log2(2D / W)"), nl(**{"code-block": True}),
        t("Make primary buttons large"), nl(list="checked"),
        t("Put frequent actions near the cursor"), nl(list="checked"),
        t("Use screen edges and corners (infinite width)"), nl(list="unchecked"),
    ), hci, days_ago=2)

    note(student, "Process scheduling algorithms", delta(
        t("CPU scheduling"), nl(header=2),
        t("FCFS: simple, but suffers from the convoy effect."), nl(list="bullet"),
        t("SJF: optimal average waiting time; needs burst estimates."), nl(list="bullet"),
        t("Round Robin: time quantum q; good response time."), nl(list="bullet"),
        t("Remember: ", bold=True), t("starvation", underline=True), t(" can happen with priority scheduling; fix it with aging."), nl(),
    ), os_, favorite=True, days_ago=1, files=[("lecture-5-slides.pdf", pdf("Lecture 5: CPU Scheduling"), "application/pdf", "pdf")])

    note(student, "Deadlocks: the four Coffman conditions", delta(
        t("Mutual exclusion, hold and wait, no preemption, circular wait. Break any one to prevent deadlock."), nl(),
    ), os_, days_ago=6)

    note(student, "Normalization cheat sheet", delta(
        t("Normal forms"), nl(header=2),
        t("1NF", bold=True), t(": atomic values, no repeating groups"), nl(list="bullet"),
        t("2NF", bold=True), t(": 1NF + no partial dependency on a composite key"), nl(list="bullet"),
        t("3NF", bold=True), t(": 2NF + no transitive dependencies"), nl(list="bullet"),
        t("BCNF", bold=True), t(": every determinant is a candidate key"), nl(list="bullet"),
    ), dbs, days_ago=3)

    note(student, "Eigenvalues intuition", delta(
        t("An eigenvector keeps its direction under a linear transformation; the eigenvalue is how much it is stretched."), nl(),
        t("Av = λv", font="Merriweather", size="20"), nl(align="center"),
    ), la, days_ago=9)

    note(student, "Project ideas for the semester", delta(
        t("Accessible note-taking app (this one!)"), nl(list="checked"),
        t("Campus navigation with AR"), nl(list="unchecked"),
        t("Voice-first quiz bot"), nl(list="unchecked"),
    ), None, days_ago=4)

    shared = note(teacher, "Assignment 2: usability evaluation brief", delta(
        t("Assignment 2"), nl(header=2),
        t("Run a heuristic evaluation of a campus website with "), t("3 to 5 evaluators", bold=True), t("."), nl(),
        t("Submit a severity-rated findings table"), nl(list="ordered"),
        t("Include annotated screenshots"), nl(list="ordered"),
        t("Due: end of week 9", bold=True, color="#F43F5E"), nl(),
    ), None, days_ago=1, files=[("assignment-2-brief.pdf", pdf("Assignment 2 - Usability Evaluation"), "application/pdf", "pdf")])
    db.session.add(SharedNote(note_id=shared.id, shared_by_user_id=teacher.id, shared_with_user_id=student.id))

    db.session.commit()
    print("Demo data created. Sign in as student@demo.app / demo1234")


if __name__ == "__main__":
    app = create_app()
    with app.app_context():
        if "--reset" in sys.argv:
            db.drop_all()
            db.create_all()
        seed()
