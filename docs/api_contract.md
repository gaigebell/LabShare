# HTTP 契约 v0

页面 GET / 和 GET /{模块} 输出 HTML。探针和 /api/v1 下使用 UTF-8 JSON。业务入口当前均为 GET 占位，固定返回 501。替换占位时由模块负责人同步更改测试和契约。禁止页面自行认定预约成功。

|当前路径|HTTP 与内容|
|---|---|
|GET /health|200，data 为 {"service":"labshare","status":"ok"}，不连库|
|GET /health/db|参数化 SELECT 成功 200，data 为 {"database":"ok"}，配置或连接失败 503 DATABASE_UNAVAILABLE|
|GET /api/v1/{模块}|501 NOT_IMPLEMENTED，模块名见下表|

```json
{"ok":true,"data":{"service":"labshare","status":"ok"},"error":null}
```

```json
{"ok":false,"data":null,"error":{"code":"NOT_IMPLEMENTED","message":"预约分配接口尚未实现"}}
```

## M3 接口提案（尚不可调用）

以下路径都以 /api/v1 为前缀。字段 snake_case，BIGINT ID 对前端序列化为十进制字符串，时间 ISO 8601 带 +08:00，日期 YYYY-MM-DD。列表 data 含 items、page、page_size、total。默认第 1 页，每页 20，最多 100。

|成员 / 模块|方法与相对路径|关键输入 → 返回|
|---|---|---|
|A auth|POST /auth/login、/auth/logout|username、password → 会话及角色，响应不含密码|
|A master-data|GET、POST /master-data/instruments|laboratory_id、category_id 或资产字段 → 仪器列表或详情|
|A qualifications|POST /qualifications，PATCH /qualifications/{id}|technician_id、category_id、valid_from、valid_until → 当前期限|
|B reservations|POST /reservations，POST /reservations/{id}/assign 或 /cancel|创建传 applicant_id、group_id、instrument_id、start_at、end_at、sample_count，分配传 technician_id → id、status|
|B experiments|POST /experiments/{reservation_id}/start 或 /complete|完成传 actual_samples → 状态与实际时间|
|C maintenance|POST /maintenance，PATCH /maintenance/{id}，POST /maintenance/{id}/cancel|instrument_id、start_at、end_at、reason → 计划状态|
|C incidents|POST /incidents，PATCH /incidents/{id}|instrument_id、description 或处理结果 → 异常和仪器状态|
|C resources|GET /resources|date、category_id、可选时间窗 → 可用仪器和剩余秒数、样品数|
|C reports|GET /reports/workload 或 /reports/monthly|month、laboratory_id → 工作量或月报|

创建成功 201，其他成功 200。400 INVALID_INPUT、401 UNAUTHENTICATED、403 FORBIDDEN、404 NOT_FOUND、409 SLOT_CONFLICT / QUOTA_EXCEEDED / INVALID_STATE、422 QUALIFICATION_INVALID 为业务提案。现有框架级错误用 HTTP_404、HTTP_405 等，未处理异常 500 INTERNAL_ERROR。客户端按 code 处理，message 仅展示。
