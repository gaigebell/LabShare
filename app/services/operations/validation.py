# 实现责任人：陈思睿
"""Inputs shared by maintenance, incidents and analytics (China Standard Time)."""

from datetime import datetime, timedelta, timezone

from ...api import ApiError


def invalid(message):
    raise ApiError(400, "INVALID_INPUT", message)


def object_data(value):
    if not isinstance(value, dict):
        invalid("请提交表单对象")
    return value


def positive(value):
    text = str(value)
    if not text.isascii() or not text.isdigit() or len(text) > 20 or not 0 < int(text) < 2**64:
        invalid("编号或数量须为正整数")
    return int(text)


def content(value):
    if not isinstance(value, str) or not 1 <= len(value.strip()) <= 500:
        invalid("请填写 1 至 500 个字符")
    return value.strip()


def local_time(value):
    try:
        t = datetime.fromisoformat(value)
        if t.tzinfo:
            t = t.astimezone(timezone(timedelta(hours=8))).replace(tzinfo=None)
        if not 1000 <= t.year <= 9998 or t.microsecond:
            raise ValueError
        return t
    except (TypeError, ValueError, OverflowError):
        invalid("请填写有效的日期和时间（精确到秒）")


def interval(data):
    start, end = (local_time(data.get(k)) for k in ("start_at", "end_at"))
    if start >= end:
        invalid("开始时间须早于结束时间")
    return start, end
