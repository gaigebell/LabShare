# LabShare · 高校大型仪器共享与实验预约管理系统

数据库系统课程设计，截止 2027-01-18 00:00。**M0 工程初始化**已提供 Flask 页面、健康检查、MySQL 结构草案与测试。九个业务 Blueprint 的 API 暂返回 501。高级数据库对象、鉴权、万单生成、索引对比和并发抢约待后续阶段实现。

## Windows 快速启动

使用 PowerShell 进入仓库根目录。准备 Git、Python 3.12、uv 和已启动的 Docker Desktop（Linux 容器，Compose v2+）。命令直接使用虚拟环境解释器，无需调整 PowerShell 执行策略。

首次创建环境时执行以下命令。已有 .venv 时跳过第一行，setup_env 只在 .env 不存在时生成两个随机本地密码。

```powershell
uv venv --python 3.12 .venv
uv pip install --python .venv\Scripts\python.exe -r requirements.txt
.\.venv\Scripts\python.exe -m scripts.setup_env
```

也可以用 Python 3.12 的 python -m venv .venv 和 .\.venv\Scripts\python.exe -m pip install -r requirements.txt 替代前两行。手动配置时复制 .env.example 为 .env，分别填写两个强密码。不要提交 .env。环境变量优先于文件。

启动数据库、应用结构草案，再运行 Flask。默认 MySQL 端口 33084 仅绑定本机，端口冲突先修改 .env 的 MYSQL_PORT。

```powershell
docker compose up -d --wait mysql
.\.venv\Scripts\python.exe -m scripts.init_database
.\.venv\Scripts\python.exe -m flask --app app run --host 127.0.0.1 --port 5000
```

打开 [开发总览](http://127.0.0.1:5000/)、[应用存活](http://127.0.0.1:5000/health) 和 [数据库就绪](http://127.0.0.1:5000/health/db)。Bootstrap 及报表页 Chart.js 从 CDN 加载，基础样式在本地。仅开发使用，不对外暴露。只做页面或单测时可跳过 MySQL 与建表，此时数据库探针可能返回 503。

首次建卷时 MySQL 自动创建库与开发账号。初始化器按 01 → 02 → 03 执行 CREATE TABLE IF NOT EXISTS，可重跑补表，不会升级已有表。MySQL DDL 会隐式提交，中断后先核对实际表结构。其余 SQL 目录仅为分工入口。切勿把初始化或测试指向正式库。

停止前台 Flask 使用 Ctrl+C。docker compose stop mysql 保留数据，下次重新执行 up。修改 .env 密码不会同步更新旧卷中的账号，保留原凭据，必要时在库内协调改密。排查时先看 docker compose ps 和 docker compose logs --tail 50 mysql，分享前脱敏。不要删除数据卷来修复连接问题。

## 验证

在另一终端运行。默认只跑单元测试，--mysql 必须有已建表的数据库。最后一条展示 B 的独立入口，可将两处 member_b 同换为 member_a 或 member_c。

```powershell
.\.venv\Scripts\python.exe scripts\run_tests.py -q
.\.venv\Scripts\python.exe scripts\run_tests.py --mysql -q
.\.venv\Scripts\python.exe scripts\run_tests.py --mysql tests/unit/member_b tests/integration/member_b
```

2026-12-18 本机验证采用 Python 3.12.10、Flask 3.1.3、Connector/Python 9.7.0、pytest 9.2.0、MySQL 8.4.13。容器 healthy，16 张 InnoDB / utf8mb4 表，初始化连续执行两次。默认 17 passed、8 skipped，显式 --mysql 共 25 passed。真实 HTTP 的 /、/health、/health/db 均为 200。原始输出在初始化电脑的 artifacts/demo/m0.txt，默认忽略。双会话用例仅核对 CONNECTION_ID，不覆盖抢约。未做浏览器视觉验收。

## 目录和协作

```text
app/         Flask 工厂、config.py、api.py、database.py
             routes/、services/、templates/、static/
database/    schema/、triggers/、procedures/、views/、indexes/、permissions/、seed/
tests/       unit/、integration/、concurrency/、performance/、conftest.py
scripts/     setup_env、init_database、run_tests，另有三个 M4 占位脚本
docs/        14 份需求、设计、协作及验收文档
artifacts/   screenshots/、benchmarks/、demo/（仅跟踪空目录标记）
```

|成员|分支|第一步|
|---|---|---|
|A|feature/member-a-master|核对档案、资质与公共样例，负责公共文件集成|
|B|feature/member-b-reservation|确认预约关联、时间边界和行锁协议|
|C|feature/member-c-analytics|核对维护、异常与月报口径|

使用各自的独立克隆或工作树，按 [团队约定](docs/team_plan.md) 每日合入测试通过的变更。公共接口先讨论，由指定负责人修改。

- 范围与进度见 [需求](docs/requirements.md)、[追踪矩阵](docs/requirements_traceability.md)、[里程碑](docs/milestones.md)。
- 开发前先读 [架构](docs/architecture.md)、[接口](docs/api_contract.md)、[业务规则](docs/business_rules.md)、[待决问题](docs/decision_log.md)。
- 数据库评审见 [ER 图](docs/er_diagram.md)、[字典](docs/data_dictionary.md)、[3NF 初审](docs/normalization.md)、[安全设计](docs/security_design.md)。
- 验收见 [测试计划](docs/test_plan.md)、[演示顺序](docs/demo_plan.md)。
