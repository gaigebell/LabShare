from flask import Blueprint, render_template, session, request, g

from ..api import success
from ..services.member_a import account

bp = Blueprint("auth", __name__)


@bp.get("/auth")
def page():
    return render_template("member_a/auth.html")


@bp.get("/api/v1/auth")
def current():
    return success(g.user)


@bp.post("/api/v1/auth/login")
def login():
    uid, role = account.login(request.get_json())
    session.clear()
    session.permanent = True
    session["user_id"] = uid
    session["role"] = role
    return success({"role": role})


@bp.post("/api/v1/auth/logout")
def logout():
    session.clear()
    return success({})


@bp.get("/api/v1/auth/profile")
def profile():
    return success({"items": account.profile(g.user)})
