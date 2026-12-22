# HTTP 课程版

GET /health、/health/db 分别探测应用和数据库。页面使用与模块同名的路径。以下业务路径均带 /api/v1 前缀，成功返回 {ok:true,data,error:null}，失败返回 {ok:false,data:null,error:{code,message}}。创建 201，其余成功 200。输入 400、未登录 401、越权 403、目标不存在 404、冲突或触发器拒绝 409、不可用 503。传 JSON 对象，业务时间以北京时间为准，ID 按不透明值传递。

|路径|方法及字段|
|---|---|
|/auth/login，/auth/logout|POST username、password；退出无参数|
|/auth，/auth/profile|GET 当前身份、技术员本人视图|
|/master-data|GET 本室人员、仪器、类别|
|/master-data/technicians 或 instruments|POST，PATCH /{id}，POST /{id}/retire。人员 staff_no,name,contact。仪器 asset_no,name,category_id,open_time,close_time,daily_limit_seconds,daily_sample_limit|
|/qualifications|GET 含 expiring、history，POST 或 PATCH /{id} 传 technician_id,category_id,grade,valid_from,valid_until|
|/reservations|GET page，POST applicant_id,group_id,instrument_id,start_at,end_at,sample_count|
|/reservations/{id}/candidates，/assign，/cancel|GET 候选，POST 分配传 technician_id，POST 取消|
|/experiments|GET page，POST /{id}/start，POST /{id}/complete 传 actual_samples|
|/maintenance|GET，POST instrument_id,start_at,end_at,reason，PATCH /{id} 同仪器改期，POST /{id}/cancel|
|/incidents|GET，POST instrument_id,description,可选 reservation_id 和 reported_at，PATCH /{id} 传 resolution|
|/resources|GET start_at,end_at,sample_count 和可选 category_id|
|/reports|GET 技术员，GET /workload 传 technician_id,start_at,end_at，GET /monthly 传 month=YYYY-MM|

登录、退出和本人查询之外的业务操作只开放给主管。实验室取自服务器会话映射。
