# DB05 索引验证

在独立开发库初始化后运行 `python -m scripts.generate_test_data`，再运行
`python -m scripts.benchmark_indexes`。在同一连接的临时 InnoDB 快照中实际移除再建立
`ix_reservation_slot_c(instrument_id,start_at,end_at)`，不修改原表。固定查询记录最多的仪器
与日期。两次查询的非空有序结果必须完全相同。各预热三次再计时九次取中位数，包含传输与读取；
另存 EXPLAIN ANALYZE 计划中的实际扫描行数、耗时。不要跨主机或不同种子比较绝对耗时。
