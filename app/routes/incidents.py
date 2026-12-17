"""Member C · 异常事件。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("incidents", __name__)


@bp.get("/incidents")
def page():
    return render_template("member_c/incidents.html")


@bp.get("/api/v1/incidents")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "异常事件接口尚未实现")
