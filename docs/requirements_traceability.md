# 需求追踪矩阵

以下为终验计划，路径不表示已有实现或证据。实际 M0 结果见 README。完整路径省略共同目录前缀时，同格后续文件与第一个文件同目录。每次验收记录提交号、用例输出和脱敏证据。

|课程要求|负责人|对应代码文件|测试用例或复核|截图或演示证据|
|---|---|---|---|---|
|F01 档案、登录|A|app/routes/master_data.py、auth.py|tests/integration/member_a/test_master.py::test_deactivate|artifacts/screenshots/master.png|
|F02 资质登记续期|A|app/routes/qualifications.py|tests/integration/member_a/test_qual.py::test_renew|artifacts/screenshots/renew.png|
|F03 预约分配、限额|B|app/routes/reservations.py|tests/integration/member_b/test_booking.py::test_assign_limits|artifacts/screenshots/booking.png|
|F03 执行与取消|B|app/routes/experiments.py、reservations.py|tests/integration/member_b/test_execution.py::test_lifecycle|artifacts/screenshots/execution.png|
|F04 维护冲突|C|app/routes/maintenance.py|tests/integration/member_c/test_plan.py::test_overlap|artifacts/screenshots/maintenance.png|
|F05 异常与状态审计|C|app/routes/incidents.py、database/triggers/maintenance_incident_triggers.sql|tests/integration/member_c/test_incident.py::test_history|artifacts/screenshots/history.png|
|F06 可用资源|C|app/routes/resources.py|tests/integration/member_c/test_query.py::test_capacity|artifacts/screenshots/resources.png|
|F07 工作量|C|app/routes/reports.py|tests/integration/member_c/test_query.py::test_workload|artifacts/screenshots/workload.png|
|F08 月报|C|app/routes/reports.py|tests/integration/member_c/test_query.py::test_monthly|artifacts/screenshots/monthly.png|
|DB01 3NF、主外键及历史保留|A/B/C 各表|database/schema/01_core.sql、02_reservation.sql、03_maintenance_incident.sql；docs/normalization.md|tests/integration/test_schema.py::test_tables + 人工依赖审查|artifacts/demo/er-review.md|
|DB02 Trigger|A|database/triggers/qualification_triggers.sql|tests/integration/member_a/test_qual.py::test_audit|artifacts/screenshots/trigger.png|
|DB03 Stored Procedure|B|database/procedures/member_b.sql|tests/integration/member_b/test_booking.py::test_procedure|artifacts/screenshots/procedure.png|
|DB04 View|C|database/views/member_c.sql|tests/integration/member_c/test_query.py::test_views|artifacts/screenshots/views.png|
|DB05 Index 与性能|C|database/indexes/member_c.sql、scripts/benchmark_indexes.py|tests/performance/test_indexes.py::test_plans|artifacts/benchmarks/plans.txt|
|DB06 Transaction|B|app/database.py、database/procedures/member_b.sql|tests/integration/member_b/test_execution.py::test_atomic_failure|artifacts/demo/rollback.txt|
|DB07 双连接并发预约|B|scripts/demo_concurrency.py、database/procedures/member_b.sql|tests/concurrency/test_booking.py::test_one_winner|artifacts/demo/race.txt|
|DB08 Roles 与 GRANT|A|database/permissions/roles.sql|tests/integration/member_a/test_roles.py::test_deny_direct_write|artifacts/screenshots/grants.png|
|DB09 一万条预约|B|scripts/generate_test_data.py|tests/integration/member_b/test_volume.py::test_count|artifacts/demo/count.txt|
|M0 MySQL 与健康检查|A|docker-compose.yml、app/database.py、app/__init__.py|tests/integration/test_database.py::test_database_health|artifacts/demo/m0.txt|
