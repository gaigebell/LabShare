from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.member_c import analytics

bp = Blueprint("resources", __name__)


@bp.get("/resources")
def page():
    return render_template("member_c/resources.html")


@bp.get("/api/v1/resources")
def resources():
    return success(analytics.resources(g.user["laboratory_id"], request.args))
