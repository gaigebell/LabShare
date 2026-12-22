# 实现责任人：钟启隽
import pytest


@pytest.mark.parametrize("path", [
    "/auth",
    "/master-data",
    "/qualifications",
])
def test_module_page_and_authentication(client, path):
    assert client.get(path).status_code == 200
    response = client.get("/api/v1" + path)
    assert response.status_code == 401
    payload = response.json
    assert payload["ok"] is False
    assert payload["data"] is None
    assert payload["error"]["code"] == "UNAUTHENTICATED"
    assert payload["error"]["message"]
