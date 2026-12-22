# 实现责任人：唐林
import pytest

from scripts.generate_test_data import generate


@pytest.mark.integration
def test_count():
    assert generate() == 10_000
    assert generate() == 10_000
