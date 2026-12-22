# 实现责任人：陈思睿
from datetime import datetime

import pytest

from app.api import ApiError
from app.services.operations.validation import content, interval, local_time, positive


@pytest.mark.parametrize("path", [
    "/maintenance",
    "/incidents",
    "/resources",
    "/reports",
])
def test_page_requires_login_for_data(client, path):
    assert client.get(path).status_code == 200
    response = client.get("/api/v1" + path)
    assert response.status_code == 401
    payload = response.json
    assert payload["ok"] is False
    assert payload["data"] is None
    assert payload["error"]["code"] == "UNAUTHENTICATED"
    assert payload["error"]["message"]


@pytest.mark.parametrize("value", [0, -1, "-2", "1.5", True, None, 2**64])
def test_positive_ids(value):
    with pytest.raises(ApiError):
        positive(value)


def test_time_and_text():
    assert local_time("2027-01-01T16:00:00Z") == datetime(2027, 1, 2)
    assert content(" 校准 ") == "校准"
    with pytest.raises(ApiError):
        content("  ")
    with pytest.raises(ApiError):
        interval({"start_at": "2027-01-01", "end_at": "2027-01-01"})
    with pytest.raises(ApiError):
        local_time("2027-02-29")
