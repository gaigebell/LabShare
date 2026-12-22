# 实现责任人：钟启隽
from werkzeug.security import check_password_hash
from app.api import ApiError
from app.database import connection


def login(body):
    if not isinstance(body, dict) or not all(isinstance(body.get(k), str) and body[k]
                                             for k in ("username", "password")):
        raise ApiError(400, "INVALID_INPUT", "请输入账号和密码")
    with connection() as db, db.cursor(dictionary=True) as cur:
        cur.execute("""SELECT u.id,u.password_hash,u.role_code FROM system_user u
            LEFT JOIN technician t ON t.id=u.technician_id
            LEFT JOIN supervisor s ON s.id=u.supervisor_id
            WHERE u.username=%s AND u.is_active AND (t.is_active OR s.is_active)""",
                    (body["username"],))
        row = cur.fetchone()
        if not row or not check_password_hash(row["password_hash"], body["password"]):
            raise ApiError(401, "LOGIN_FAILED", "账号或密码错误，或账号已停用")
        return row["id"], row["role_code"]


def profile(user):
    if user["role"] != "TECHNICIAN":
        raise ApiError(403, "FORBIDDEN", "仅限技术员")
    with connection(identity=user["username"]) as db, db.cursor(dictionary=True) as cur:
        cur.execute("SELECT * FROM v_my_profile WHERE id=%s", (user["technician_id"],))
        return cur.fetchall()
