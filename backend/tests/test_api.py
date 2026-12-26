import io
import json
import os
import sys

import pytest

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

from app import create_app, db  # noqa: E402
from app.config import TestConfig  # noqa: E402

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
JPEG = b"\xff\xd8\xff\xe0" + b"\x00" * 64
PDF = b"%PDF-1.4\n" + b"\x00" * 64


@pytest.fixture()
def client():
    app = create_app(TestConfig)
    with app.test_client() as c:
        yield c
    with app.app_context():
        db.drop_all()


def signup(client, email="alice@example.com", password="secret123"):
    res = client.post("/api/auth/signup", json={"email": email, "password": password})
    assert res.status_code == 201, res.get_json()
    return {"Authorization": f"Bearer {res.get_json()['token']}"}


def create_note(client, headers, **fields):
    body = {"title": "Lecture 1", "content": "Fitts's law"} | fields
    res = client.post("/api/notes", json=body, headers=headers)
    assert res.status_code == 201, res.get_json()
    return res.get_json()


def upload(client, headers, note_id, data, name):
    return client.post(
        f"/api/notes/{note_id}/files",
        data={"file": (io.BytesIO(data), name, "application/octet-stream")},
        headers=headers,
        content_type="multipart/form-data",
    )


# ── auth ────────────────────────────────────────────────────────────────────

def test_signup_login_me(client):
    signup(client)
    res = client.post("/api/auth/login", json={"email": "ALICE@example.com", "password": "secret123"})
    assert res.status_code == 200
    token = res.get_json()["token"]
    me = client.get("/api/auth/me", headers={"Authorization": f"Bearer {token}"}).get_json()
    assert me["user"]["email"] == "alice@example.com"


def test_auth_errors(client):
    signup(client)
    assert client.post("/api/auth/signup", json={"email": "alice@example.com", "password": "secret123"}).status_code == 409
    assert client.post("/api/auth/signup", json={"email": "bad", "password": "secret123"}).status_code == 400
    assert client.post("/api/auth/login", json={"email": "alice@example.com", "password": "nope"}).status_code == 401
    assert client.get("/api/notes").status_code == 401
    assert client.get("/api/notes", headers={"Authorization": "Bearer junk"}).status_code == 401


# ── notes ───────────────────────────────────────────────────────────────────

def test_rich_text_note_roundtrip_and_search(client):
    h = signup(client)
    delta = [{"insert": "Usability "}, {"insert": "heuristics", "attributes": {"bold": True}}, {"insert": "\n"}]
    note = create_note(client, h, title="Nielsen", content_delta=delta, content=None)
    assert json.loads(note["content_delta"]) == delta

    found = client.get("/api/notes?search=heuristics", headers=h).get_json()["notes"]
    assert [n["id"] for n in found] == [note["id"]]


def test_favorite_toggle_does_not_bump_updated_at(client):
    h = signup(client)
    note = create_note(client, h)
    res = client.patch(f"/api/notes/{note['id']}", json={"is_favorite": True}, headers=h).get_json()
    assert res["is_favorite"] is True
    assert res["updated_at"] == note["updated_at"]
    favs = client.get("/api/notes?favorite=1", headers=h).get_json()["notes"]
    assert len(favs) == 1


def test_cannot_access_someone_elses_note(client):
    a = signup(client)
    b = signup(client, "bob@example.com")
    note = create_note(client, a)
    assert client.get(f"/api/notes/{note['id']}", headers=b).status_code == 403
    assert client.delete(f"/api/notes/{note['id']}", headers=b).status_code == 403


# ── files ───────────────────────────────────────────────────────────────────

def test_upload_detects_real_type(client):
    """Images sent as application/octet-stream used to be stored as 'pdf'."""
    h = signup(client)
    note = create_note(client, h)
    png = upload(client, h, note["id"], PNG, "diagram.png").get_json()
    jpg = upload(client, h, note["id"], JPEG, "photo.jpg").get_json()
    pdf = upload(client, h, note["id"], PDF, "slides.pdf").get_json()
    assert (png["file_type"], jpg["file_type"], pdf["file_type"]) == ("image", "image", "pdf")
    assert jpg["mime_type"] == "image/jpeg"

    res = client.get(png["url"], headers=h)
    assert res.status_code == 200 and res.data == PNG and res.mimetype == "image/png"


def test_upload_rejects_bad_files_and_enforces_limit(client):
    h = signup(client)
    note = create_note(client, h)
    assert upload(client, h, note["id"], b"MZ\x90\x00 not allowed", "virus.exe").status_code == 400
    for i in range(3):
        assert upload(client, h, note["id"], PNG, f"{i}.png").status_code == 201
    assert upload(client, h, note["id"], PNG, "4.png").status_code == 400


def test_delete_file(client):
    h = signup(client)
    note = create_note(client, h)
    f = upload(client, h, note["id"], PDF, "a.pdf").get_json()
    assert client.delete(f"/api/files/{f['id']}", headers=h).status_code == 200
    assert client.get(f"/api/notes/{note['id']}", headers=h).get_json()["files"] == []


# ── sharing ─────────────────────────────────────────────────────────────────

def test_share_flow(client):
    a = signup(client)
    b = signup(client, "bob@example.com")
    note = create_note(client, a)
    f = upload(client, a, note["id"], PNG, "x.png").get_json()

    assert client.post(f"/api/notes/{note['id']}/share", json={"emails": ["ghost@example.com"]}, headers=a).status_code == 404
    assert client.post(f"/api/notes/{note['id']}/share", json={"emails": ["alice@example.com"]}, headers=a).status_code == 400
    res = client.post(f"/api/notes/{note['id']}/share", json={"recipient_emails": ["bob@example.com"]}, headers=a)
    assert res.get_json()["shared_count"] == 1

    shared = client.get("/api/shared-notes", headers=b).get_json()["notes"]
    assert shared[0]["title"] == "Lecture 1"
    assert shared[0]["shared_by"]["email"] == "alice@example.com"
    # recipient can view the attachment
    assert client.get(f"/api/files/{f['id']}", headers=b).status_code == 200


def test_deleting_shared_note_works(client):
    """Used to crash: deleting a shared note violated NOT NULL on shared_notes.note_id."""
    a = signup(client)
    b = signup(client, "bob@example.com")
    note = create_note(client, a)
    client.post(f"/api/notes/{note['id']}/share", json={"emails": ["bob@example.com"]}, headers=a)
    assert client.delete(f"/api/notes/{note['id']}", headers=a).status_code == 200
    assert client.get("/api/shared-notes", headers=b).get_json()["notes"] == []


def test_copy_survives_original_deletion(client):
    """Copies used to point at the original's files, which vanished on delete."""
    a = signup(client)
    b = signup(client, "bob@example.com")
    note = create_note(client, a)
    upload(client, a, note["id"], PNG, "x.png")
    client.post(f"/api/notes/{note['id']}/share", json={"emails": ["bob@example.com"]}, headers=a)

    copy = client.post(f"/api/notes/{note['id']}/copy", headers=b).get_json()
    client.delete(f"/api/notes/{note['id']}", headers=a)

    copy_file = client.get(f"/api/notes/{copy['id']}", headers=b).get_json()["files"][0]
    assert client.get(copy_file["url"], headers=b).data == PNG


def test_revoke_and_leave_share(client):
    a = signup(client)
    b = signup(client, "bob@example.com")
    note = create_note(client, a)
    client.post(f"/api/notes/{note['id']}/share", json={"emails": ["bob@example.com"]}, headers=a)
    recipients = client.get(f"/api/notes/{note['id']}/shares", headers=a).get_json()["recipients"]
    assert client.delete(f"/api/notes/{note['id']}/shares/{recipients[0]['user_id']}", headers=a).status_code == 200
    assert client.get("/api/shared-notes", headers=b).get_json()["notes"] == []


# ── subjects ────────────────────────────────────────────────────────────────

def test_subjects_crud_and_filtering(client):
    h = signup(client)
    hci = client.post("/api/subjects", json={"name": "HCI", "color": "#8b5cf6", "icon": "design"}, headers=h).get_json()
    assert hci["color"] == "#8B5CF6"
    assert client.post("/api/subjects", json={"name": "hci"}, headers=h).status_code == 409

    n1 = create_note(client, h, subject_id=hci["id"])
    create_note(client, h, title="Unfiled")

    subjects = client.get("/api/subjects", headers=h).get_json()["subjects"]
    assert subjects[0]["note_count"] == 1
    filtered = client.get(f"/api/notes?subject_id={hci['id']}", headers=h).get_json()["notes"]
    assert [n["id"] for n in filtered] == [n1["id"]]
    assert len(client.get("/api/notes?subject_id=none", headers=h).get_json()["notes"]) == 1

    # deleting a subject keeps its notes
    assert client.delete(f"/api/subjects/{hci['id']}", headers=h).status_code == 200
    assert client.get(f"/api/notes/{n1['id']}", headers=h).get_json()["subject_id"] is None


def test_cannot_file_note_under_someone_elses_subject(client):
    a = signup(client)
    b = signup(client, "bob@example.com")
    subj = client.post("/api/subjects", json={"name": "Private"}, headers=a).get_json()
    res = client.post("/api/notes", json={"title": "x", "subject_id": subj["id"]}, headers=b)
    assert res.status_code == 404
    assert client.post("/api/notes", json={"title": "x", "subject_id": "abc"}, headers=b).status_code == 404


def test_unknown_api_route_returns_json(client):
    res = client.get("/api/does-not-exist")
    assert res.status_code == 404 and "error" in res.get_json()


# ── Demo accounts and the daily reset job ─────────────────────────────────────

def login(client, email, password="demo1234"):
    res = client.post("/api/auth/login", json={"email": email, "password": password})
    assert res.status_code == 200, res.get_json()
    return {"Authorization": f"Bearer {res.get_json()['token']}"}


def test_demo_reset_endpoint_requires_the_cron_secret(client):
    # Disabled entirely until CRON_SECRET is configured.
    assert client.get("/api/cron/reset-demo").status_code == 404
    client.application.config["CRON_SECRET"] = "cron-secret"
    assert client.get("/api/cron/reset-demo").status_code == 401
    assert client.get("/api/cron/reset-demo", headers={"Authorization": "Bearer wrong"}).status_code == 401
    res = client.get("/api/cron/reset-demo", headers={"Authorization": "Bearer cron-secret"})
    assert res.status_code == 200
    assert res.get_json()["notes"] == 8 and res.get_json()["subjects"] == 4


def test_demo_reset_restores_demo_accounts_and_spares_real_users(client):
    client.application.config["CRON_SECRET"] = "cron-secret"
    cron = {"Authorization": "Bearer cron-secret"}
    assert client.get("/api/cron/reset-demo", headers=cron).status_code == 200

    student = login(client, "student@demo.app")
    notes = client.get("/api/notes", headers=student).get_json()["notes"]
    assert len(notes) == 7
    assert len(client.get("/api/shared-notes", headers=student).get_json()["notes"]) == 1

    # A real user keeps their own note and a copy of a demo note...
    alice = signup(client)
    own = create_note(client, alice, title="Alice's note")
    # ...while a visitor vandalises the demo account.
    for n in notes:
        client.delete(f"/api/notes/{n['id']}", headers=student)
    client.patch("/api/auth/me", json={"display_name": "Vandal"}, headers=student)
    create_note(client, student, title="Spam")
    client.post(f"/api/notes/{own['id']}/share", json={"emails": ["student@demo.app"]}, headers=alice)

    assert client.get("/api/cron/reset-demo", headers=cron).status_code == 200

    student = login(client, "student@demo.app")
    titles = {n["title"] for n in client.get("/api/notes", headers=student).get_json()["notes"]}
    assert len(titles) == 7 and "Spam" not in titles
    assert client.get("/api/auth/me", headers=student).get_json()["user"]["display_name"] == "Ayesha Khan"
    shared = client.get("/api/shared-notes", headers=student).get_json()["notes"]
    assert [n["title"] for n in shared] == ["Assignment 2: usability evaluation brief"]
    # Alice's own note is untouched.
    assert client.get(f"/api/notes/{own['id']}", headers=alice).get_json()["title"] == "Alice's note"
