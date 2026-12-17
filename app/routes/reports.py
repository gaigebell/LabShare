"""Member C · 统计报表。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("reports", __name__)


@bp.get("/reports")
def page():
    return render_template("member_c/reports.html")


@bp.get("/api/v1/reports")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "统计报表接口尚未实现")
