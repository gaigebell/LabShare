# 3NF 初审

分析建立在当前业务假设上。3NF 要求对每个非平凡依赖 X → A，X 是超键或 A 为主属性。字段为原子值，无逗号列表。以下按候选键列出决定因素，M1 根据 D01–D07 复核。

|关系|决定因素 → 其他事实|
|---|---|
|center、instrument_category、research_group|id 或 code → 名称、启用标记|
|supervisor、technician、applicant、system_user|id 或各自工号、申请编号、用户名 → 各自档案字段。技术员只存实验室键|
|laboratory|id 或 (center_id, code) → 主管、名称、启用。主管资料由独立表决定|
|instrument|id 或 asset_no → 实验室、类别、状态、开放窗、上限。中心由实验室求出，不重复保存|
|qualification|id 或 (technician_id, category_id) → 当前有效起止。人员与类别均不能单独决定期限|
|applicant_group|(applicant_id, group_id) → 成员启用标志，当前假定双方均可多对多|
|reservation|id 或 booking_no → 本次成员组合、资源、计划、状态和执行事实。允许同一人不同组预约，不保存仪器类别、实验室或人员姓名|
|maintenance、incident|各自 id → 仪器、区间或报告时间、状态及处理事实|
|qualification_audit、history_log|事件 id → 参与对象、时间、当次变更前后值和操作者。旧值是事件事实，不能由当前档案推回|

唯一复合主键的非键字段依赖完整键，未见部分依赖。当前假设下非键字段之间无独立传递依赖，剩余量、工作时长和利用率在查询时推导。若改为申请人固定单组，应将预约改为引用成员关系标识并重新检查依赖。若一单多次执行，另拆 execution。若支持调室，需时间化归属以保证历史报表。
