from flask import Flask, render_template

from . import database
from .api import ApiError, register_errors, success
from .routes import BLUEPRINTS


def create_app(config=None):
    app = Flask(__name__)
    if config:
        app.config.update(config)
    register_errors(app)
    for blueprint in BLUEPRINTS:
        app.register_blueprint(blueprint)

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
