# 实现责任人：钟启隽
from flask import jsonify
from mysql.connector import Error as MySQLError
from werkzeug.exceptions import HTTPException

from .config import ConfigurationError


class ApiError(Exception):
    """Only expose messages safe for end users."""

    def __init__(self, status, code, message):
        super().__init__(message)
        self.status = status
        self.code = code
        self.message = message


def success(data, status=200):
    return jsonify(ok=True, data=data, error=None), status


def failure(status, code, message):
    return jsonify(ok=False, data=None, error={"code": code, "message": message}), status


def register_errors(app):
    @app.errorhandler(ApiError)
    def handle_api(error):
        return failure(error.status, error.code, error.message)

    @app.errorhandler(HTTPException)
    def handle_http(error):
        response = error.get_response()
        body, _ = failure(error.code, f"HTTP_{error.code}", error.name)
        response.set_data(body.get_data())
        response.content_type = body.content_type
        return response

    @app.errorhandler(ConfigurationError)
    @app.errorhandler(MySQLError)
    def handle_database(error):
        if getattr(error, "errno", None) == 1644:
            return failure(409, "BUSINESS_RULE", error.msg)
        if getattr(error, "errno", None) in (1062, 3819, 1452, 1213, 1205):
            return failure(409, "CONFLICT", "编号重复、数据约束冲突或资源忙，请检查后重试")
        app.logger.error("Database failure (%s)", type(error).__name__)
        return failure(503, "DATABASE_UNAVAILABLE", "数据库暂不可用")

    @app.errorhandler(Exception)
    def handle_unknown(error):
        app.logger.error("Unexpected failure (%s)", type(error).__name__)
        return failure(500, "INTERNAL_ERROR", "服务内部错误")
