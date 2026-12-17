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

## M1 今天可以开始的工作

1. A 核对主管基数、资质续期和人员停用。补重复工号、无效时间、历史保留用例，提出公共样例 ID。
2. B 评审组成员与分配时点，将相邻时段、重叠一分钟、每日上限正好用尽写成测试表，画出加锁顺序。
3. C 验证维护及事件外键，列出多异常与维护重叠的状态优先级，手算一个月的报表小样并提交口径问题。

## 每日流程

从本地 main 执行 git switch feature/member-a-master（其余成员替换分支）。在独立克隆中如无本地分支，先从共同基线创建。当前没有远程，交换分支需另行约定托管或 git bundle。

每日开始在功能分支合入 main。遵循 [统一契约](api_contract.md)，每个功能同提交正反例，先运行自己的测试，再执行全量 --mysql。每日一次由集成人逐支审阅，在临时集成分支按 A → B → C 合并，空库建表、全量测试和启动检查通过后快进 main。失败留在功能或集成分支修复，main 随时可运行。提交说明列明关联 F/DB 编号、变更、测试和证据。
