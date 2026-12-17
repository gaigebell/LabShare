"""Member A · 用户认证。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("auth", __name__)


@bp.get("/auth")
def page():
    return render_template("member_a/auth.html")


@bp.get("/api/v1/auth")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "用户认证接口尚未实现")
