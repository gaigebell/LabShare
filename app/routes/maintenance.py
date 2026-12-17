"""Member C · 维护计划。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("maintenance", __name__)


@bp.get("/maintenance")
def page():
    return render_template("member_c/maintenance.html")


@bp.get("/api/v1/maintenance")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "维护计划接口尚未实现")
