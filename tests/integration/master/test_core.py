# 实现责任人：钟启隽
from uuid import uuid4

import pytest
from mysql.connector import IntegrityError


@pytest.mark.integration
def test_unique_center_and_restricted_delete(mysql_db):
    with mysql_db.cursor() as cursor:
        code = uuid4().hex
        insert = "INSERT INTO center (code, name) VALUES (%s, %s)"
        cursor.execute(insert, (code, "中心"))
        center_id = cursor.lastrowid
        with pytest.raises(IntegrityError) as duplicate:
            cursor.execute(insert, (code, "重名"))
        assert duplicate.value.errno == 1062

        cursor.execute(
            "INSERT INTO supervisor (staff_no, name) VALUES (%s, %s)", (code, "主管")
        )
        cursor.execute(
            "INSERT INTO laboratory (center_id, supervisor_id, code, name) "
            "VALUES (%s, %s, %s, %s)", (center_id, cursor.lastrowid, code, "光学室")
        )
        with pytest.raises(IntegrityError) as restricted:
            cursor.execute("DELETE FROM center WHERE id = %s", (center_id,))
        assert restricted.value.errno == 1451
