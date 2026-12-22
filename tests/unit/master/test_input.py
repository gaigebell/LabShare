# 实现责任人：钟启隽
import pytest
from datetime import time
from app.api import ApiError
from app.services.master.records import window, number


def test_form_limits():
    assert number({"samples": "100"}, "samples", 100) == 100
    for invalid in (0, -1, 101, True, [], "1.5"):
        with pytest.raises(ApiError):
            number({"samples": invalid}, "samples", 100)
    with pytest.raises(ApiError):
        window({"a":"09:00","b":"09:00"}, "a","b",time)


def test_login_checks(client):
    assert client.post("/api/v1/auth/login", json={}).status_code == 400
    assert client.post("/api/v1/auth/login", json={}, headers={"Origin":"https://example.org"}).status_code == 403
