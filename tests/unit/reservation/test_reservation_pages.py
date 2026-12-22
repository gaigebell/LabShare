# 实现责任人：唐林
from datetime import datetime

import pytest

from app.api import ApiError
from app.services.reservation import bookings


@pytest.mark.parametrize("path", ["/reservations", "/experiments"])
def test_module_page_and_access_control(client, path):
    page = client.get(path)
    assert page.status_code == 200
    assert 'id="queue"' in page.text
    response = client.get("/api/v1" + path)
    assert response.status_code == 401
    payload = response.json
    assert payload["ok"] is False
    assert payload["data"] is None
    assert payload["error"]["code"] == "UNAUTHENTICATED"
    assert payload["error"]["message"]


@pytest.mark.parametrize("bad", [0, -3, 3.7, True, None, "5e3", "1 OR 1=1", 2**32])
def test_reject_bad_samples(bad):
    with pytest.raises(ApiError, match="正整数"):
        bookings.positive({"sample_count": bad}, "sample_count")


@pytest.mark.parametrize("bad", [None, "", "2027-02-29T09:00", "2026-01-02", "2000-01-01T12:23:00.234"])
def test_reject_bad_times(bad):
    with pytest.raises(ApiError, match="时间"):
        bookings.local_time(bad)


def test_timezones_and_precision():
    assert bookings.local_time("2027-01-01T01:00:01Z") == datetime(2027, 1, 1, 9, 0, 1)
    assert bookings.local_time("2027-01-01T09:00") == datetime(2027, 1, 1, 9)
    assert bookings.serialize({"id": 2**63}) == {"id": str(2**63)}
    assert bookings.positive({"sample_count": "1"}, "sample_count") == 1


@pytest.mark.parametrize("end", ["2027-02-11T09:00", "2027-02-11T08:00", "2027-02-12T00:00"])
def test_bad_interval_rejected_before_write(end):
    with pytest.raises(ApiError, match="同日"):
        bookings.create(1, dict(applicant_id=1, group_id=1, instrument_id=1,
                                sample_count=1, start_at="2027-02-11T09:00", end_at=end))
