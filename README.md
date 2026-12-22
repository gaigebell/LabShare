# LabShare · 高校大型仪器共享与实验预约管理系统

Python 3.12、Flask、MySQL Connector/Python、MySQL 8.4 InnoDB、Bootstrap 和 Chart.js。A 钟启隽负责基础、权限与集成，B 唐林负责预约与执行，C 陈思睿负责维护、异常和统计。功能与证据见[矩阵](docs/requirements_traceability.md)，规则见[决策](docs/decision_log.md)。

## Windows 首次运行

选择独立工作树，先启动 Docker Desktop。下列命令在仓库根目录执行。已有 .venv 与 .env 时跳过创建。每个工作树使用独立项目名、端口和密码。集成库项目名为 labshare-integration，默认端口 33084。A、B、C 开发库用 labshare-a、labshare-b、labshare-c，端口分别为 33085、33086、33087。不要在已有卷上切换项目名或覆盖口令。

```powershell
py -3.12 -m venv .venv
$py = ".\.venv\Scripts\python.exe"
& $py -m pip install -r requirements.txt
& $py -m scripts.setup_env
# 需要改端口时先在自己的 .env 设置 MYSQL_PORT
docker compose -p labshare-integration up -d --wait mysql
& $py -m scripts.init_database --demo
& $py -m scripts.install_roles
& $py -m flask --app app run --host 127.0.0.1 --port 5084
```

访问 [工作台](http://127.0.0.1:5084/)。首次 --demo 在 .env 写入随机登录口令，manager、manager2 分别对应 DEMO_MANAGER、DEMO_MANAGER2，tech1、tech2 分别对应 DEMO_TECH1、DEMO_TECH2。只在本机编辑器查看，不要截屏或提交。DB_ 开头的口令是数据库凭据。每次重启 Flask 需重新登录。

日常启动只需启动同名 Compose 项目和 Flask。停止用 Ctrl+C 和 docker compose -p labshare-integration stop mysql，保留卷。不要删除数据卷。/health 不连库，/health/db 实际探测。无外网时表格和基础样式仍可用。

## 初始化与复验

--demo 仅用于新的独立库。初始化器依次安装 schema、views、procedures、triggers、indexes，然后按需导入 seed 并创建演示登录账号。重装高级对象用 python -m scripts.init_database，不加 --demo，随后重跑 install_roles 恢复过程授权。专用本机非复制实例关闭 binlog，无需授予开发账号 SUPER。已有 M0 数据先读[迁移说明](docs/migration.md)。安装角色使用本机 Compose 管理身份，Web 请求使用单独受限身份。

```powershell
$env:PYTHONUTF8=1
$py = ".\.venv\Scripts\python.exe"
& $py scripts/run_tests.py -q
# 下列步骤仅在已装角色、含固定样例的独立实验库执行
& $py -m scripts.generate_test_data
& $py -m scripts.benchmark_indexes
& $py -m scripts.demo_concurrency
& $py scripts/run_tests.py --mysql -q
git diff --check
git diff --cached --check
```

真实回归会写入测试档案和历史记录。性能脚本仅修改会话临时副本。抢约脚本保存输出后取消自身的演示单。原始证据见本机 artifacts/demo、artifacts/benchmarks、artifacts/screenshots，默认不随 Git 分发。运行说明和设计均为本地教学实验，未配置公网部署。

[接口](docs/api_contract.md) · [ER](docs/er_diagram.md) · [字典](docs/data_dictionary.md) · [规范化](docs/normalization.md) · [测试](docs/test_plan.md) · [分工](docs/team_plan.md)

## 最终交付

业务目录和负责人见[分工说明](docs/team_plan.md)。运行 `python -m scripts.export_sql` 从数据库源文件生成 artifacts/sql 中的编号脚本和一键结构脚本，具体见[安装顺序](docs/sql_delivery.md)。重生成后请使用新文件打包，避免引用旧版本。
