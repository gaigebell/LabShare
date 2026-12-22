from flask import Blueprint, render_template, request, g
from ..api import success
from ..services.member_a import records

bp = Blueprint("qualifications", __name__)


@bp.get("/qualifications")
def page():
    return render_template("member_a/qualifications.html")


@bp.get("/api/v1/qualifications")
def qualifications():
    return success(records.qualifications(g.user["laboratory_id"]))


@bp.post("/api/v1/qualifications")
@bp.patch("/api/v1/qualifications/<int:key>")
def qualify(key=None):
    uid = records.qualify(g.user["laboratory_id"], request.get_json(), key)
    return success({"id": uid}, 200 if key else 201)
