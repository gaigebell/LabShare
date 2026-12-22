# 课程验收矩阵

集成库 MySQL 8.4.13，2026-12-22。tests/integration 各成员的主要测试文件为 member_a/test_directory_a.py、member_b/test_booking_b.py、member_c/test_maintenance_c.py。截图位于 artifacts/screenshots，原始结果在 artifacts/demo 和 artifacts/benchmarks。

|编号|交付与责任人|实际测试或证据|
|---|---|---|
|F01|A 主管、技术员登录，档案的创建、修改、停用|test_assets、test_staff_visibility，master.png、profile.png|
|F02|A 登记和续期，个人筛选及 30 天提醒|test_renew_and_scope，expiry.png、renew.png|
|F03|B 预约候选、分配、取消、执行|test_assign_limits、test_qualification_and_scope、test_lifecycle、test_api_workflow，booking.png、execution.png|
|F04|C 维护和时段互斥|test_overlap、test_active_plan，trigger.png、maintenanceCancel.png|
|F05|C 异常和恢复|test_history、test_running_restore，history.png|
|F06|C SQL 资源与余量|test_capacity，occupied.png|
|F07|C SQL 工作量与关联异常|test_monthly、test_http，workload.png|
|F08|C 月报|test_monthly，monthly.png|
|DB01|三方建表、函数依赖及历史|tests/integration/test_schema.py、test_core_a.py、docs/normalization.md|
|DB02|A 资质，B 分配与执行，C 维护异常与状态|database/triggers，以上业务测试|
|DB03|B 预约过程，C 维护校验与月度统计过程|test_lifecycle、test_overlap、test_monthly|
|DB04|A 本人与到期视图，C 维护和状态视图|test_db_roles、test_active_plan|
|DB05|C 临时副本索引对照|tests/performance/test_indexes_c.py，benchmarks/plans.txt|
|DB06|B、公共层事务|test_atomic_failure、test_rollback_on_failure|
|DB07|B 争用与回滚后的等待者|tests/concurrency/test_contention_b.py，demo/race.txt|
|DB08|A 真实角色与 GRANT|test_db_roles、test_staff_visibility|
|DB09|B 一万条可复现数据|tests/integration/member_b/test_volume_b.py|

默认 44 通过、33 个真实库用例跳过，--mysql 全量 77 通过。
