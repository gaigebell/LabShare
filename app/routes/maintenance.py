# 实现责任人：陈思睿
from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.operations import operations

bp = Blueprint("maintenance", __name__)


@bp.get("/maintenance")
def page():
    return render_template("operations/maintenance.html")


@bp.get("/api/v1/maintenance")
def plans():
    return success(operations.listing(g.user["laboratory_id"], incidents=False))


@bp.post("/api/v1/maintenance")
def create():
    return success(operations.save_plan(g.user["laboratory_id"], request.get_json()), 201)


@bp.patch("/api/v1/maintenance/<int:record>")
def modify(record):
    return success(operations.save_plan(g.user["laboratory_id"], request.get_json(), record))


@bp.post("/api/v1/maintenance/<int:record>/cancel")
def cancel(record):
    return success(operations.cancel(g.user["laboratory_id"], record))
