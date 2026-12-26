from werkzeug.security import check_password_hash, generate_password_hash

from app import db
from app.api import bp
from app.api.helpers import EMAIL_RE, error, generate_token, json_body, token_required
from app.models import User


def _auth_response(user: User, status: int = 200):
    return {"token": generate_token(user.id), "user": user.to_dict()}, status


@bp.post("/auth/signup")
def signup():
    data = json_body()
    email = str(data.get("email") or "").strip().lower()
    password = str(data.get("password") or "")
    display_name = str(data.get("display_name") or "").strip()[:80] or None

    if not email or not password:
        return error("Email and password are required.")
    if not EMAIL_RE.match(email):
        return error("Please enter a valid email address.")
    if len(password) < 6:
        return error("Password must be at least 6 characters.")
    if User.query.filter_by(email=email).first():
        return error("An account with this email already exists.", 409)

    user = User(email=email, display_name=display_name, password_hash=generate_password_hash(password))
    db.session.add(user)
    db.session.commit()
    return _auth_response(user, 201)


@bp.post("/auth/login")
def login():
    data = json_body()
    email = str(data.get("email") or "").strip().lower()
    password = str(data.get("password") or "")

    if not email or not password:
        return error("Email and password are required.")

    user = User.query.filter_by(email=email).first()
    if user is None or not check_password_hash(user.password_hash, password):
        return error("Incorrect email or password.", 401)
    return _auth_response(user)


@bp.get("/auth/me")
@token_required
def me(current_user: User):
    return {"user": current_user.to_dict()}


@bp.patch("/auth/me")
@token_required
def update_me(current_user: User):
    data = json_body()
    if "display_name" in data:
        name = str(data.get("display_name") or "").strip()[:80]
        current_user.display_name = name or None
    db.session.commit()
    return {"user": current_user.to_dict()}
