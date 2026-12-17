"""Member C · 资源查询。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("resources", __name__)


@bp.get("/resources")
def page():
    return render_template("member_c/resources.html")


@bp.get("/api/v1/resources")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "资源查询接口尚未实现")
