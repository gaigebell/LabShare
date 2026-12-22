# 实现责任人：钟启隽
from secrets import token_hex
from flask import Flask, render_template, request, session, g

from . import database
from .api import ApiError, register_errors, success
from .routes import BLUEPRINTS


def create_app(config=None):
    app = Flask(__name__)
    app.config.update(SECRET_KEY=token_hex(32), SESSION_COOKIE_SAMESITE="Strict",
                      MAX_CONTENT_LENGTH=1024 * 1024, PERMANENT_SESSION_LIFETIME=8 * 3600)
    if config:
        app.config.update(config)
    register_errors(app)
    for blueprint in BLUEPRINTS:
        app.register_blueprint(blueprint)

    @app.before_request
    def authenticate():
        if not request.path.startswith("/api/v1/"):
            return
        if request.method not in ("GET", "HEAD") and request.headers.get("Origin"):
            if request.headers["Origin"] != request.host_url.rstrip("/"):
                raise ApiError(403, "FORBIDDEN", "请从本站提交")
        if request.path == "/api/v1/auth/login":
            return
        uid = session.get("user_id")
        if uid:
            with database.connection() as db, db.cursor(dictionary=True) as cur:
                cur.execute("""SELECT u.id,u.role_code AS role,u.username,u.technician_id,
                    COALESCE(t.laboratory_id,l.id) laboratory_id FROM system_user u
                    LEFT JOIN technician t ON u.technician_id=t.id AND t.is_active
                    LEFT JOIN supervisor s ON u.supervisor_id=s.id AND s.is_active
                    LEFT JOIN laboratory l ON l.supervisor_id=s.id AND l.is_active
                    WHERE u.id=%s AND u.is_active AND (t.id IS NOT NULL OR l.id IS NOT NULL)""", (uid,))
                g.user = cur.fetchone()
        if not g.get("user"):
            raise ApiError(401, "UNAUTHENTICATED", "请先登录")
        if g.user["role"] != "SUPERVISOR" and request.path not in (
            "/api/v1/auth","/api/v1/auth/logout","/api/v1/auth/profile"
        ):
            raise ApiError(403, "FORBIDDEN", "技术员只能查看本人信息")

    @app.get("/")
    def home():
        return render_template("index.html")

    @app.get("/health")
    def health():
        return success({"service": "labshare", "status": "ok"})

    @app.get("/health/db")
    def database_health():
        if not database.ping_database():
            raise ApiError(503, "DATABASE_UNAVAILABLE", "数据库探测失败")
        return success({"database": "ok"})

    return app
