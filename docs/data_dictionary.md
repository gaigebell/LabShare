# 数据字典 课程版

精确类型、长度、索引与 CHECK 以 database/schema 中的建表语句为准。除 applicant_group 外统一 id BIGINT UNSIGNED 自增主键。所有 *_id 与父键同型，? 表示可空，U 表示唯一，FK 默认限制删除。业务时间为本地 DATETIME，开放时刻为 TIME。以 01、02、03 的实际 DDL 为准。

|表|关键字段与关系|用途|
|---|---|---|
|center|code U, name, is_active|中心|
|supervisor|staff_no U, name, is_active|主管档案|
|laboratory|center_id → center, supervisor_id U → supervisor, code, name, is_active|中心内 code 唯一|
|technician|laboratory_id → laboratory, staff_no U, name, contact, is_active|技术员，离职停用|
|instrument_category|code U, name, is_active|操作类别|
|instrument|laboratory_id → laboratory, category_id → instrument_category, asset_no U, name, status, open_time, close_time, daily_limit_seconds, daily_sample_limit|资产、每日开放窗和限额|
|system_user|username U, password_hash, role_code, supervisor_id? U, technician_id? U, is_active|应用账号，非 MySQL 账户|
|qualification|technician_id → technician, category_id → instrument_category, grade, valid_from, valid_until|人员和类别组合唯一，当前有效区间|
|qualification_audit|qualification_id → qualification, actor_id → system_user, changed_at, old_from?, old_until?, new_from, new_until|登记或续期事件，旧值成对为空或有值|
|research_group|code U, name, is_active|申请课题组|
|applicant|applicant_no U, name, is_active|申请人|
|applicant_group|主键 (applicant_id → applicant, group_id → research_group), is_active|成员关系，退出停用|
|reservation|booking_no U, (applicant_id, group_id) → applicant_group, instrument_id → instrument, technician_id? → technician, status, start_at, end_at, sample_count, actual_start?, actual_end?, actual_samples?, created_at|计划与执行，单次执行|
|maintenance|instrument_id → instrument, start_at, end_at, status, reason|维护区间与撤销状态|
|incident|instrument_id → instrument, reservation_id? → reservation, technician_id? → technician, reported_at, description, status, resolution?, resolved_at?|异常及处理|
|history_log|instrument_id? → instrument, actor_id? → system_user, changed_at, old_status?, new_status?, reason, source_type, source_id?, old_data?|状态变更事实，自动操作可空|

跨行冲突、额度、资质有效及合法状态转移由触发器、受控过程和事务协调实现。停用不等于删除，外键只能阻止删除已引用对象，仍须撤销运行账号的 DELETE 权限。
