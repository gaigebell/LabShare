"""Member A · 基础信息。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("master_data", __name__)


@bp.get("/master-data")
def page():
    return render_template("member_a/master_data.html")


@bp.get("/api/v1/master-data")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "基础信息接口尚未实现")
