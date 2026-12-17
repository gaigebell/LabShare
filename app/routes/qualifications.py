"""Member A · 操作资质。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("qualifications", __name__)


@bp.get("/qualifications")
def page():
    return render_template("member_a/qualifications.html")


@bp.get("/api/v1/qualifications")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "操作资质接口尚未实现")
