"""Member B · 实验执行。"""

from flask import Blueprint, render_template

from ..api import ApiError

bp = Blueprint("experiments", __name__)


@bp.get("/experiments")
def page():
    return render_template("member_b/experiments.html")


@bp.get("/api/v1/experiments")
def preview():
    raise ApiError(501, "NOT_IMPLEMENTED", "实验执行接口尚未实现")
