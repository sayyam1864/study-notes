"""Application configuration.

Everything is driven by environment variables so the same code runs locally
(SQLite, no setup) and on Vercel (Postgres via DATABASE_URL).
"""

import logging
import os

from sqlalchemy.pool import NullPool

BASE_DIR = os.path.abspath(os.path.dirname(__file__))
BACKEND_DIR = os.path.dirname(BASE_DIR)

log = logging.getLogger(__name__)

_DEV_SECRET = "dev-secret-change-me-in-production-please"
ON_VERCEL = bool(os.environ.get("VERCEL"))


def _database_url() -> str:
    """Resolve the database URL.

    * ``DATABASE_URL`` (e.g. Neon / Vercel Postgres) wins when set.
    * On Vercel without a database we fall back to SQLite in /tmp so the app
      still boots, but data is wiped whenever the function is recycled.
    * Locally we use ``backend/instance/study_notes.db``.
    """
    url = os.environ.get("DATABASE_URL") or os.environ.get("POSTGRES_URL")
    if url:
        # SQLAlchemy needs an explicit driver; Neon/Heroku style URLs use postgres://
        if url.startswith("postgres://"):
            url = "postgresql+psycopg://" + url[len("postgres://"):]
        elif url.startswith("postgresql://"):
            url = "postgresql+psycopg://" + url[len("postgresql://"):]
        return url

    if ON_VERCEL:
        log.warning("DATABASE_URL is not set: using ephemeral SQLite in /tmp.")
        return "sqlite:////tmp/study_notes.db"

    instance_dir = os.path.join(BACKEND_DIR, "instance")
    os.makedirs(instance_dir, exist_ok=True)
    return "sqlite:///" + os.path.join(instance_dir, "study_notes.db")


class Config:
    SECRET_KEY = os.environ.get("SECRET_KEY", _DEV_SECRET)
    JWT_SECRET_KEY = os.environ.get("JWT_SECRET_KEY", SECRET_KEY)
    JWT_EXPIRY_HOURS = int(os.environ.get("JWT_EXPIRY_HOURS", 72))

    SQLALCHEMY_DATABASE_URI = _database_url()
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    # Serverless functions are short-lived: don't hold idle Postgres connections
    # open between invocations (use Neon's pooled connection string instead).
    SQLALCHEMY_ENGINE_OPTIONS = (
        {"poolclass": NullPool}
        if ON_VERCEL and SQLALCHEMY_DATABASE_URI.startswith("postgresql")
        else {"pool_pre_ping": True}
    )

    # Vercel caps request bodies at 4.5 MB, so attachments are uploaded one per
    # request and each is limited to MAX_UPLOAD_MB.
    MAX_UPLOAD_MB = float(os.environ.get("MAX_UPLOAD_MB", 4))
    MAX_CONTENT_LENGTH = int((MAX_UPLOAD_MB + 0.5) * 1024 * 1024)
    MAX_FILES_PER_NOTE = int(os.environ.get("MAX_FILES_PER_NOTE", 3))

    # Comma-separated list of allowed origins for CORS ("*" for any).
    CORS_ORIGINS = os.environ.get("CORS_ORIGINS", "*")

    # Shared secret for the daily demo-reset cron job (Vercel sends it as a
    # Bearer token). Leave unset to disable /api/cron/reset-demo.
    CRON_SECRET = os.environ.get("CRON_SECRET")


class TestConfig(Config):
    TESTING = True
    SQLALCHEMY_DATABASE_URI = "sqlite:///:memory:"
    JWT_SECRET_KEY = "test-secret-key-that-is-long-enough-for-hs256"
    CRON_SECRET = None


def check_secret(app) -> None:
    """Refuse to run a deployment signed with the public development secret.

    The fallback secret is committed to the repository, so anyone could forge
    login tokens with it. Locally that is fine; on Vercel it is not.
    """
    if ON_VERCEL and app.config["JWT_SECRET_KEY"] == _DEV_SECRET:
        raise RuntimeError(
            "SECRET_KEY is not set. Add a long random SECRET_KEY in your Vercel "
            "project settings (Settings > Environment Variables) and redeploy."
        )
