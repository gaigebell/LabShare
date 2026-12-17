"""Member B · 预约分配。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("reservations", __name__)


@bp.get("/reservations")
def page():
    return render_template("member_b/reservations.html")


@bp.get("/api/v1/reservations")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "预约分配接口尚未实现")
