import pytest


@pytest.mark.parametrize("path", [
    "/maintenance",
    "/incidents",
    "/resources",
    "/reports",
])
def test_module_page_and_placeholder(client, path):
    assert client.get(path).status_code == 200
    response = client.get("/api/v1" + path)
    assert response.status_code == 501
    payload = response.json
    assert payload["ok"] is False
    assert payload["data"] is None
    assert payload["error"]["code"] == "NOT_IMPLEMENTED"
    assert payload["error"]["message"]
