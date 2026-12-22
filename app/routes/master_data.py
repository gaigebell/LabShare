# 实现责任人：钟启隽
from flask import Blueprint, render_template, request, g
from ..api import success
from ..services.master import records

bp = Blueprint("master_data", __name__)


@bp.get("/master-data")
def page():
    return render_template("master/master_data.html")


@bp.get("/api/v1/master-data")
def directory():
    return success(records.directory(g.user["laboratory_id"]))


@bp.post("/api/v1/master-data/<kind>")
@bp.patch("/api/v1/master-data/<kind>/<int:key>")
def save(kind, key=None):
    uid = records.save(g.user["laboratory_id"], kind, request.get_json(), key)
    return success({"id": uid}, 200 if key else 201)


@bp.post("/api/v1/master-data/<kind>/<int:key>/retire")
def retire(kind, key):
    return success({"id": records.save(g.user["laboratory_id"], kind, {}, key, True)})
