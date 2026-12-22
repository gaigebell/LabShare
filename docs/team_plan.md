# 三人协作约定

|负责人与固定分支|数据库所有权|Flask 路由名及对应页面|独立验证|
|---|---|---|---|
|A · feature/member-a-master|01_core、qualification_triggers、角色授权|auth、master_data、qualifications|tests/unit/member_a、tests/integration/member_a|
|B · feature/member-b-reservation|02_reservation、reservation_triggers、预约写入协议|reservations、experiments|tests/unit/member_b、tests/integration/member_b、tests/concurrency|
|C · feature/member-c-analytics|03_maintenance_incident、maintenance_incident_triggers、报表和索引实验|maintenance、incidents、resources、reports|tests/unit/member_c、tests/integration/member_c、tests/performance|

- 每人独占 app/services/member_x/、app/templates/member_x/、app/static/member_x/、database/{procedures,views,indexes,seed}/member_x.sql，x 是小写成员字母。各自的 routes/ 文件已注册，可在文件内增设端点。测试文件名带成员后缀，避免同名导入。
- A 维护中心、主管、实验室、技术员、类别、仪器、资质及审计、账号和权限。B 维护组、申请人、成员关系、预约、分配、限额、实验与并发，拥有 generate_test_data 和 demo_concurrency。C 维护计划、事件、History_Log、状态、资源及工作量和月报，拥有 benchmark_indexes。
- A 暂任集成人，单独编辑公共配置、应用工厂、蓝图清单、基础模板、共享样式、初始化器、conftest、主文档和依赖。其他成员在分支说明变更需求。公共表、枚举、接口、锁顺序须三方讨论并在 decision_log 留痕，由对应文件唯一负责人落地，禁止各自直接改公共文件。
- 每人用独立本地库。共用一台电脑时分别指定不同工作目录、MYSQL_PORT 和 docker compose -p labshare-a 等项目名，各自启动不同 Flask 端口。不要共享 .env、容器卷或虚拟环境。先加载完整基线，再用各自 seed，以固定编号引用共同样例。跨模块依赖可在单测替换服务，集成测试必须走真实库。

组长钟启隽负责 A 和集成，唐林负责 B，陈思睿负责 C。各成员使用独立工作树。公共变更在单独集成分支按 A → B → C 审阅，空库安装与全量验证后快进 main。提交信息的 A/B/C 表示任务归属，Git 作者使用当前环境身份。
