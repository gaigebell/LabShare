# 实现责任人：唐林
from flask import Blueprint, g, render_template, request

from ..api import success
from ..services.reservation import bookings

bp = Blueprint("reservations", __name__)


@bp.get("/reservations")
def page():
    return render_template("reservation/reservations.html")


@bp.get("/api/v1/reservations")
def overview():
    return success(bookings.overview(g.user["laboratory_id"], request.args.get("page", 1)))


@bp.post("/api/v1/reservations")
def create():
    return success(bookings.create(g.user["laboratory_id"], request.get_json()), 201)


@bp.get("/api/v1/reservations/<int:booking>/candidates")
def candidates(booking):
    return success({"items": bookings.candidates(g.user["laboratory_id"], booking)})


@bp.post("/api/v1/reservations/<int:booking>/assign")
def assign(booking):
    return success(bookings.change(g.user["laboratory_id"], booking, "assign", request.get_json()))


@bp.post("/api/v1/reservations/<int:booking>/cancel")
def cancel(booking):
    return success(bookings.change(g.user["laboratory_id"], booking, "cancel", {}))
