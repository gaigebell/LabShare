# M0 到课程版的增量迁移方案

此次验证使用四个独立空库。以下是已有数据时的迁移方案，未在已有用户库执行。CREATE TABLE IF NOT EXISTS 不升级旧表。

1. 停止写入，备份结构、数据和授权，先在隔离副本演练。保存各表 COUNT、按月汇总、外键和唯一约束清单。每个 ALTER 独立执行并核对 SHOW CREATE TABLE，DDL 不放在业务事务中。
2. A 查 laboratory 按 supervisor_id 计数大于 1 的行。逐室确认主管后再加唯一键。为 technician 增加可空 contact，qualification 增加可空 grade，system_user 增加可空、唯一的 supervisor_id 和 technician_id 外键。由授权人员按真实联系方式、考核记录、账号身份回填，拒绝猜测。检查无缺项后设必填与互斥约束，同步 01 的仪器状态及样品限制。
3. B 排查非正样品、未知状态、实际开始结束和样品不匹配的预约。人工核对历史后按 02 增加 chk_booking_samples、chk_booking_state、chk_booking_execution。保留原主外键和单号。
4. C 查维护有效状态和异常结案字段。按 03 给 incident 增加可空 reservation_id 和受限外键，只回填可核对的关联。history_log 放宽 instrument_id、old_status、new_status，增加 source_type、source_id、old_data，旧状态记录保留 INSTRUMENT 类型。补 03 中的检查约束与索引。
5. 逐表比对候选库 DDL，重装高级对象，禁止对旧库运行 --demo。生产账号按真实身份单独授权，不使用样例账号创建器。核对对象与历史总数、抽查旧资质、异常和预约，按测试计划验证预约争用、授权及失败回滚。失败时停止切换，以备份恢复到独立副本并保留原卷。
