# 实现责任人：钟启隽
import pytest

from app import create_app
from app.database import connection


def pytest_addoption(parser):
    parser.addoption("--mysql", action="store_true", help="Enable real MySQL tests")


def pytest_collection_modifyitems(config, items):
    if config.getoption("--mysql"):
        return
    for item in items:
        if {"integration", "concurrency", "performance"}.intersection(item.keywords):
            item.add_marker(pytest.mark.skip(reason="requires --mysql"))


@pytest.fixture
def client():
    return create_app({"TESTING": True}).test_client()


@pytest.fixture
def mysql_db(request):
    if not request.config.getoption("--mysql"):
        pytest.skip("requires --mysql")
    with connection() as db:
        try:
            yield db
        finally:
            db.rollback()
