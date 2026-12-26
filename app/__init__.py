from flask import Flask, send_from_directory
from flask_sqlalchemy import SQLAlchemy
from app.config import Config
import os

db = SQLAlchemy()


def create_app(config_class=Config):
    """Application factory."""
    app = Flask(__name__, instance_relative_config=True)
    app.config.from_object(config_class)

    # Initialise extensions
    db.init_app(app)

    # Register blueprints
    from app.routes import bp
    app.register_blueprint(bp, url_prefix="/api")

    # Serve uploaded files
    @app.route("/uploads/<path:filename>")
    def uploaded_file(filename):
        upload_dir = app.config["UPLOAD_FOLDER"]
        return send_from_directory(upload_dir, filename)

    # Create all tables if they don't exist
    with app.app_context():
        db.create_all()

    return app
