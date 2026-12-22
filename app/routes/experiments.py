# 实现责任人：唐林
from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.reservation import bookings

bp = Blueprint("experiments", __name__)


@bp.get("/experiments")
def page():
    return render_template("reservation/experiments.html")


@bp.get("/api/v1/experiments")
def overview():
    return success(bookings.overview(g.user["laboratory_id"], request.args.get("page", 1), execution=True))


@bp.post("/api/v1/experiments/<int:booking>/start")
def start(booking):
    return success(bookings.change(g.user["laboratory_id"], booking, "start", {}))


@bp.post("/api/v1/experiments/<int:booking>/complete")
def complete(booking):
    return success(bookings.change(g.user["laboratory_id"], booking, "complete", request.get_json()))
