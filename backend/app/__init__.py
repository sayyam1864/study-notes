from flask import Flask, jsonify, request
from flask_cors import CORS
from flask_sqlalchemy import SQLAlchemy
from sqlalchemy import event
from sqlalchemy.engine import Engine
from werkzeug.exceptions import HTTPException

from app.config import Config, check_secret

db = SQLAlchemy()


@event.listens_for(Engine, "connect")
def _sqlite_foreign_keys(dbapi_connection, _record):
    """SQLite ignores ON DELETE rules unless foreign keys are switched on."""
    if dbapi_connection.__class__.__module__.startswith("sqlite3"):
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()


def create_app(config_class=Config) -> Flask:
    app = Flask(__name__)
    app.config.from_object(config_class)
    check_secret(app)

    db.init_app(app)

    origins = app.config["CORS_ORIGINS"]
    CORS(
        app,
        resources={r"/api/*": {"origins": "*" if origins == "*" else origins.split(",")}},
        expose_headers=["Content-Disposition"],
    )

    from app.api import bp

    app.register_blueprint(bp, url_prefix="/api")

    @app.errorhandler(HTTPException)
    def _http_error(exc: HTTPException):
        # Always answer API clients with JSON, never an HTML error page.
        if request.path.startswith("/api"):
            message = exc.description
            if exc.code == 413:
                message = f"File is too large. The limit is {app.config['MAX_UPLOAD_MB']:g} MB."
            return jsonify({"error": message}), exc.code
        return exc

    @app.errorhandler(Exception)
    def _unhandled(exc: Exception):
        app.logger.exception("Unhandled error: %s", exc)
        db.session.rollback()
        return jsonify({"error": "Something went wrong on the server."}), 500

    with app.app_context():
        db.create_all()

    return app
