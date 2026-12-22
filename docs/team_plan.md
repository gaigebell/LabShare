# 三人协作约定

|负责人与原开发分支|数据库所有权|Flask 路由名及对应页面|独立验证|
|---|---|---|---|
|钟启隽 · feature/member-a-master|01_core、qualification_triggers、角色授权|auth、master_data、qualifications|tests/unit/master、tests/integration/master|
|唐林 · feature/member-b-reservation|02_reservation、reservation_triggers、预约写入协议|reservations、experiments|tests/unit/reservation、tests/integration/reservation、tests/concurrency|
|陈思睿 · feature/member-c-analytics|03_maintenance_incident、maintenance_incident_triggers、报表和索引实验|maintenance、incidents、resources、reports|tests/unit/operations、tests/integration/operations、tests/performance|

- 应用与测试目录按业务命名，钟启隽负责 master 和公共集成，唐林负责 reservation，陈思睿负责 operations。SQL 文件按对象用途命名。文件头注释记录实现责任人，测试文件名全局唯一。
- A 维护中心、主管、实验室、技术员、类别、仪器、资质及审计、账号和权限。B 维护组、申请人、成员关系、预约、分配、限额、实验与并发，拥有 generate_test_data 和 demo_concurrency。C 维护计划、事件、History_Log、状态、资源及工作量和月报，拥有 benchmark_indexes。
- A 暂任集成人，单独编辑公共配置、应用工厂、蓝图清单、基础模板、共享样式、初始化器、conftest、主文档和依赖。其他成员在分支说明变更需求。公共表、枚举、接口、锁顺序须三方讨论并在 decision_log 留痕，由对应文件唯一负责人落地，禁止各自直接改公共文件。
- 每人用独立本地库。共用一台电脑时分别指定不同工作目录、MYSQL_PORT 和 docker compose -p labshare-a 等项目名，各自启动不同 Flask 端口。不要共享 .env、容器卷或虚拟环境。按 README 安装演示库和角色，以固定编号引用共同样例。跨模块依赖可在单测替换服务，集成测试必须走真实库。

组长钟启隽负责 A 和集成，唐林负责 B，陈思睿负责 C。各成员使用独立工作树。公共变更在单独集成分支按 A → B → C 审阅，空库安装与全量验证后快进 main。提交信息的 A/B/C 表示任务归属，Git 作者使用当前环境身份。
