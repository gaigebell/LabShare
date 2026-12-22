# 实现责任人：陈思睿
from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.operations import analytics

bp = Blueprint("resources", __name__)


@bp.get("/resources")
def page():
    return render_template("operations/resources.html")


@bp.get("/api/v1/resources")
def resources():
    return success(analytics.resources(g.user["laboratory_id"], request.args))
