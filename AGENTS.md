# LabShare 编程助手协作规范

适用于整个仓库。目标是让 A、B、C 能独立开发和测试，保持 `main` 可运行。默认用中文沟通，沿用现有英文代码标识符。

## 开始任务

1. 从仓库根目录运行 `git status --short --branch`，查看相关文件的工作区和暂存区差异。保留他人修改。若同一段代码已有冲突，先说明冲突，继续做不受影响的部分。
2. 按下表确认成员与文件范围。只读分析可在任意分支进行。实现功能前，若分支、任务与成员不一致，先确认目标，勿猜测身份、自动切分支或在 `main` 直接开发业务。
3. 查 [需求追踪矩阵](docs/requirements_traceability.md) 对应的 F/DB 编号，再读相关源码和测试。涉及业务时核对 [业务规则](docs/business_rules.md) 和 [决策记录](docs/decision_log.md)，涉及 HTTP 时核对 [接口契约](docs/api_contract.md)。
4. 非简单变更先简述要改的文件、影响和验证方法。只做本次任务，避免顺手重构其他模块、批量格式化或升级依赖。

## 文件归属

|成员与分支|负责范围与 `app/routes/` 文件名（省略 .py）|专属 SQL 与脚本|
|---|---|---|
|A · `feature/member-a-master`|档案、资质、认证与权限。auth、master_data、qualifications|01_core.sql、qualification_triggers.sql、permissions/roles.sql|
|B · `feature/member-b-reservation`|申请、预约、分配与执行。reservations、experiments|02_reservation.sql、reservation_triggers.sql、generate_test_data.py、demo_concurrency.py、tests/concurrency/|
|C · `feature/member-c-analytics`|维护、异常、状态日志与分析。maintenance、incidents、resources、reports|03_maintenance_incident.sql、maintenance_incident_triggers.sql、benchmark_indexes.py、tests/performance/|

- 表结构在 `database/schema/`，触发器在 `database/triggers/`，脚本在 `scripts/`。每人只改自己的 `app/{services,templates,static}/member_x/`、`database/{procedures,views,indexes,seed}/member_x.sql` 和 `tests/{unit,integration}/member_x/`，其中 x 为 a、b 或 c。测试文件名加成员后缀，如 `test_interval_b.py`。
- A 暂任集成人，负责公共文件，包括应用工厂、蓝图清单、配置、数据库与 API 公共层、共享模板和样式、初始化器、公共测试夹具、依赖、Compose 和本规范。优先在已有 Blueprint 中扩展。公共文档由集成人汇总。
- **需要跨模块改动时**，列出涉及的文件、负责人、拟变更的字段或接口、兼容影响和回归用例。公共表、枚举、API 和锁顺序须三方讨论，结论写入决策记录，由对应负责人落地。未确认时继续独立部分，可在单测模拟依赖，不改他人文件。
- D01–D07 中仍标为待确认的内容、SQL 草案和接口提案不能当作已批准规则。若任务依赖未决问题，明确指出编号和影响，勿自行敲定业务含义。详见 [团队约定](docs/team_plan.md)。

## 实现约束

- 保持 Python 3.12、Flask、MySQL Connector/Python、MySQL 8.4 InnoDB / utf8mb4、HTML、Bootstrap、JavaScript 和 Chart.js。沿用 [现有架构](docs/architecture.md)，不引入 ORM、额外服务或前端构建链。
- 路由负责 HTTP 输入输出，业务逻辑放在成员服务包。复用 `app/api.py` 的 `success()` 和 `ApiError`，保持 `ok/data/error` 结构与 HTTP 状态码。替换 501 占位时同步更新对应测试，并向集成人提供契约变更。保留 `/health` 无数据库依赖及 `/health/db` 真实探测。
- 直接 SQL 的所有外部值用 `%s` 和参数序列绑定。动态列名和排序方向只能从固定白名单选择。不得拼接用户输入。服务端校验权限与数据归属，关键业务约束须由数据库保证。
- 表设计至少满足 3NF。人员离职、仪器报废采用停用或状态更新，保留历史，禁止级联清除审计与业务记录。结构变更需同步说明 [ER 图](docs/er_diagram.md)、[字典](docs/data_dictionary.md) 和 [规范化分析](docs/normalization.md) 的影响。
- 建表依赖为 `01 → 02 → 03`。先检查 `scripts/init_database.py` 实际加载范围。`CREATE TABLE IF NOT EXISTS` 不升级旧表，变更须给出迁移与验证方案。DDL 与业务事务分开，勿用删库重建代替迁移。

### 涉及预约或资源状态写入时

1. 由最外层服务使用 `with transaction() as db:`，向子操作传递同一连接。禁止嵌套事务、子过程自行提交或在事务内吞掉错误后正常返回。失败抛异常，整体回滚。
2. 预约、维护、异常和停用等写入口统一先按主键升序 `SELECT ... FOR UPDATE` 锁定涉及的新旧仪器行，再按序锁相关技术员和业务行。即使没有预约记录也要锁仪器。资质变更锁对应技术员，避免反向加锁。
3. 获取锁后用当前读复核归属、状态、资质、开放时间、预约与维护冲突、每日机时和样品额度。区间统一为 `[start, end)`，预约同日且起点早于终点。重叠条件为 `old.start < new.end AND old.end > new.start`。
4. 业务数据、状态与日志同事务提交。触发器不能替代事务和行锁。不得绕开受控写入口为页面、导入或演示另写一套分配逻辑。

## 验证与交付

按 [README](README.md) 配置独立环境。不要共享虚拟环境、数据库卷或密码。同机多实例使用不同 Compose 项目名、MySQL 与 Flask 端口。确认指向自己的开发库后才执行建表、写入和集成测试。不得输出或提交 `.env`、真实密码、令牌及未脱敏数据。

在根目录使用 PowerShell。以下以 B 为例，A、C 替换两处成员目录名。

```powershell
$python = ".\.venv\Scripts\python.exe"
& $python scripts/run_tests.py -q
& $python scripts/run_tests.py --mysql -q tests/unit/member_b tests/integration/member_b
& $python scripts/run_tests.py --mysql -q
git diff --check
git diff --cached --check
```

- 每个功能配成功、边界和失败用例，修复缺陷加回归测试。单测不依赖 MySQL。真实库用例按类型标记 `integration`、`concurrency` 或 `performance`。默认跳过的用例单独报告。不得删除断言、放宽预期或用模拟结果冒充集成通过。
- 按 [测试计划](docs/test_plan.md) 先测模块，合入前运行全量 `--mysql`。页面变更检查实际交互。纯文档改动核对链接、命令与路径即可。无法运行时写清原因和未验证范围。
- 双连接 ID 不足以证明抢约正确。需同时争用同一仪器时段，验证一成一拒和最终有效行数。性能结论需至少 10,000 条预约、相同数据与参数、结果一致性、索引前后执行计划和实测耗时。
- 交付时说明需求编号、改动文件、实际命令与结果、未决问题和跨模块依赖。脱敏证据放在 `artifacts/`，该目录产物默认被 Git 忽略。
- 仅按已授权范围提交、合并或推送。提交时只暂存本次文件。勿清理他人工作区、强推、重写共享历史或删除数据库卷。每日由集成人在临时集成分支按 A → B → C 合并，完成空库初始化、全量测试和启动检查后再快进 `main`。
