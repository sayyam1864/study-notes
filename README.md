<div align="center">

<img src="docs/brand/avatar-512.png" alt="Study Notes logo" width="96">

# Study Notes

**A note-taking app for students and teachers: rich-text notes, colour-coded subjects, attachments and sharing, designed around accessibility.**

Built as a Human-Computer Interaction (HCI) semester project at COMSATS University, then rebuilt as v2 with a glassmorphism UI.

![Flutter](https://img.shields.io/badge/Flutter-Web-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)
![Flask](https://img.shields.io/badge/Flask-3-000000?logo=flask&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/Postgres-Neon-4169E1?logo=postgresql&logoColor=white)
![Vercel](https://img.shields.io/badge/Deploy-Vercel-000000?logo=vercel&logoColor=white)

### [▶ Live demo: study-notes-drab.vercel.app](https://study-notes-drab.vercel.app)

Sign in as **`student@demo.app`** or **`teacher@demo.app`** with password **`demo1234`**, or create your own account.<br>
The demo accounts are shared by every visitor and reset to their sample notes every day.

<img src="docs/screenshots/notes.png" alt="Notes dashboard with the glass sidebar, stats and colour-coded note cards" width="900">

</div>

## Features

**Writing**
- Rich-text editor with a Word-style toolbar: bold, italic, underline, strikethrough, inline code, fonts, sizes, text and highlight colours, headings, alignment, numbered, bulleted and checklists, quotes, code blocks, indentation and links.
- Up to 3 attachments per note (images or PDFs, 4 MB each), with image previews, a zoomable viewer and downloads.
- Word count and reading time. Unsaved-changes guard. `Ctrl+S` to save.

**Organising**
- **Subjects**: colour-coded notebooks with icons, one per course. Filter by subject from the sidebar, chips or the Subjects page.
- Favourites, live search, sorting (recently edited, newest, oldest, A to Z) and date filters (last 7 days, last 30 days, custom range).
- Grid or list view, duplicate, move between subjects.

**Sharing**
- Share a note with classmates or students by email, see who has access and revoke it.
- Recipients get a read-only view and can save their own copy, attachments included.

**Accessibility (the HCI focus)**
- Four text sizes applied across the whole app, with a live preview.
- Colour-vision modes for deuteranopia, protanopia and tritanopia that swap the accent palette.
- High-contrast mode (solid surfaces, 2 px borders, no blur or animation).
- Dark and light themes, reduce-motion toggle (also honours the OS setting).
- Full keyboard support and shortcuts (`Ctrl+N` new note, `Ctrl+K` search, `Ctrl+E` edit, `Esc` back), tooltips that double as screen-reader labels.

**Navigation**
- Responsive shell: glass sidebar on desktop, icon rail on tablets, floating bottom bar on phones.
- Real URLs for every screen (`/notes/12`, `/notes?subject=3`, `/shared/8`), so links and the back button work.

## Screenshots

| Editor | Note | Subjects |
|---|---|---|
| <img src="docs/screenshots/editor.png" alt="Rich-text editor" width="300"> | <img src="docs/screenshots/note-detail.png" alt="Note detail" width="300"> | <img src="docs/screenshots/subjects.png" alt="Subjects" width="300"> |
| **Shared with you** | **Settings** | **Sign in** |
| <img src="docs/screenshots/shared-note.png" alt="Read-only shared note" width="300"> | <img src="docs/screenshots/settings.png" alt="Accessibility settings" width="300"> | <img src="docs/screenshots/login.png" alt="Sign-in page" width="300"> |
| **Light mode** | **High contrast** | |
| <img src="docs/screenshots/light-mode.png" alt="Light theme" width="300"> | <img src="docs/screenshots/high-contrast.png" alt="High-contrast theme" width="300"> | |

<p align="center">
  <img src="docs/screenshots/mobile-notes.png" alt="Mobile notes list" width="220">
  <img src="docs/screenshots/mobile-note.png" alt="Mobile note view" width="220">
  <img src="docs/screenshots/mobile-editor.png" alt="Mobile editor" width="220">
</p>

## Tech stack

| Layer | Technology |
|---|---|
| Frontend | Flutter (web), go_router, Provider, flutter_quill, Google Fonts |
| Backend | Flask, Flask-SQLAlchemy, PyJWT |
| Database | SQLite locally, Postgres (Neon) in production |
| Hosting | Vercel: static Flutter build plus a Python serverless function |

```
.
├── api/index.py          # Vercel entry point, exposes the Flask app
├── backend/
│   ├── app/              # Flask app: models, config, api/ (auth, notes, files, sharing, subjects)
│   ├── tests/            # pytest suite
│   ├── seed_demo.py      # demo users and notes
│   └── run.py            # local dev server
├── frontend/
│   ├── lib/
│   │   ├── core/         # API client, router, formatting
│   │   ├── state/        # auth, notes store, settings, filters
│   │   ├── theme/        # aurora design tokens (dark, light, high contrast, colour-vision palettes)
│   │   ├── widgets/      # glass panels, shell, editor helpers, attachments
│   │   └── screens/      # auth, notes, editor, subjects, shared, settings
│   └── test/             # unit tests
├── scripts/vercel-build.sh
└── vercel.json
```

Attachments are stored in the database, so the app needs nothing beyond Postgres in production. File types are checked by their content (magic bytes), not by extension.

## Run it locally

**Prerequisites:** Python 3.10+ and the Flutter SDK (3.x).

**1. Backend** (runs on http://localhost:5000)

```bash
cd backend
python -m venv venv
# Windows: venv\Scripts\activate    macOS/Linux: source venv/bin/activate
pip install -r requirements-dev.txt
python seed_demo.py        # optional: demo users, subjects and notes
python run.py
```

**2. Frontend** (in a second terminal)

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

Debug builds call `http://localhost:5000/api`. To point at another API, pass `--dart-define=API_BASE_URL=https://example.com/api`.

**Demo accounts** (after `seed_demo.py`), password `demo1234`:

| Role | Email |
|---|---|
| Student | `student@demo.app` |
| Teacher | `teacher@demo.app` |

The teacher has shared an assignment brief with the student, so you can see sharing from both sides. Running `seed_demo.py` again restores the demo accounts without touching any other user.

## Deploy to Vercel

The whole app (frontend and API) deploys as one Vercel project.

1. Push the repository to GitHub and import it in Vercel. Keep the root directory as the repository root; `vercel.json` sets the build and output for you.
2. Add a Postgres database: in the project go to **Storage**, add **Neon**, and connect it. This sets `DATABASE_URL`. (Prefer Neon's *pooled* connection string.)
3. Add an environment variable `SECRET_KEY` with a long random value:
   ```bash
   python -c "import secrets; print(secrets.token_urlsafe(48))"
   ```
   The API refuses to start on Vercel without it, because the development fallback key is public.
4. Deploy. The build script downloads Flutter, builds the web app, and Vercel serves it with the API under `/api`. Database tables are created automatically when the API first starts.

Optional extras:

- `FLUTTER_VERSION`: a Flutter git tag (such as `3.32.0`) to pin the SDK used for the build.
- `CRON_SECRET`: any long random string. It turns on the daily job in `vercel.json` that restores the public demo accounts (Vercel Cron calls `/api/cron/reset-demo` with this secret). To load the demo accounts straight away, call it once yourself:
  ```bash
  curl -H "Authorization: Bearer <CRON_SECRET>" https://<your-app>.vercel.app/api/cron/reset-demo
  ```

See [`.env.example`](.env.example) for every setting.

## Tests

```bash
cd backend && pytest -q        # API: auth, notes, files, sharing, subjects, demo reset
cd frontend && flutter test    # filtering, sorting, parsing
```

## API

All endpoints are under `/api`. Everything except sign-up, login and health needs an `Authorization: Bearer <token>` header.

| Method | Endpoint | Purpose |
|---|---|---|
| `POST` | `/auth/signup`, `/auth/login` | Create an account or sign in; returns `{token, user}` |
| `GET` `PATCH` | `/auth/me` | Current profile; update display name |
| `GET` | `/notes?search=&subject_id=&favorite=1` | List your notes (`subject_id=none` for unfiled) |
| `POST` | `/notes` | Create a note (`title`, `content_delta`, `subject_id`) |
| `GET` `PATCH` `DELETE` | `/notes/<id>` | Read, update or delete a note |
| `POST` | `/notes/<id>/copy` | Duplicate a note, or save a copy of one shared with you |
| `POST` | `/notes/<id>/files` | Upload one attachment (multipart field `file`) |
| `GET` `DELETE` | `/files/<id>` | Download (`?download=1`) or delete an attachment |
| `POST` | `/notes/<id>/share` | Share with `{"emails": [...]}` |
| `GET` | `/notes/<id>/shares` | Who has access |
| `DELETE` | `/notes/<id>/shares/<user_id>` | Revoke access |
| `GET` | `/shared-notes`, `/shared-notes/<id>` | Notes shared with you |
| `DELETE` | `/shared-notes/<id>` | Remove a shared note from your list |
| `GET` `POST` | `/subjects` | List (with note counts) or create subjects |
| `PATCH` `DELETE` | `/subjects/<id>` | Rename or recolour; delete (its notes become unfiled) |
| `GET` | `/health` | Health check |
| `GET` | `/cron/reset-demo` | Restore the demo accounts (Vercel Cron only, needs `CRON_SECRET`) |

## What changed in v2

The original coursework version is the first commit in this repository. v2 rebuilt the frontend and reorganised the backend:

- New glassmorphism design system with dark, light and high-contrast themes and a responsive shell with URL-based navigation.
- Rich-text editor instead of a plain text field, and colour-coded subjects.
- Fixed bugs: web-only imports broke mobile builds; images were saved as PDFs; deleting a shared note crashed; copies shared their files with the original; editing a note with only attachments was blocked; favourites were not saved; downloads did nothing on mobile; search hit the server on every keystroke.
- Backend split into modules, with JSON errors, ownership checks on every route, content-based file validation, tests, and Postgres support for Vercel.

The original manual test log is kept in [`docs/original-test-log-v1.md`](docs/original-test-log-v1.md).
