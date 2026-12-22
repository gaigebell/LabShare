# 实现责任人：陈思睿
from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.operations import analytics

bp = Blueprint("reports", __name__)


@bp.get("/reports")
def page():
    return render_template("operations/reports.html")


@bp.get("/api/v1/reports")
def technicians():
    return success(analytics.technicians(g.user["laboratory_id"]))


@bp.get("/api/v1/reports/workload")
def workload():
    return success(analytics.workload(g.user["laboratory_id"], request.args))


@bp.get("/api/v1/reports/monthly")
def monthly():
    return success(analytics.monthly(g.user["laboratory_id"], request.args))
