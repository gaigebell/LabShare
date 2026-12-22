# 实现责任人：陈思睿
from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.operations import operations

bp = Blueprint("incidents", __name__)


@bp.get("/incidents")
def page():
    return render_template("operations/incidents.html")


@bp.get("/api/v1/incidents")
def events():
    return success(operations.listing(g.user["laboratory_id"], incidents=True))


@bp.post("/api/v1/incidents")
def report():
    return success(operations.report(g.user["laboratory_id"], request.get_json()), 201)


@bp.patch("/api/v1/incidents/<int:record>")
def resolve(record):
    return success(operations.resolve(g.user["laboratory_id"], record, request.get_json()))
