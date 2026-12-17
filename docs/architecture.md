# 系统架构

浏览器（Jinja HTML、Bootstrap、独立 JS，报表引入 Chart.js）→ Flask create_app → 九个 Blueprint → 各自服务包 → MySQL Connector/Python → MySQL 8.4 InnoDB。单体应用在主机运行，Compose 仅托管数据库。无 ORM。

- /health 验证应用存活，/health/db 独立取连接执行参数化 SELECT。模块导入和页面渲染无需数据库。路由解析输入并序列化，异常统一交给 app/api.py。
- 查询使用 connection() 和 with db.cursor()，值均通过 %s 和参数元组绑定。列名、排序方向等不可绑定标识符只能来自代码白名单。结构脚本只接受仓库中受审 SQL。
- 写服务在最外层使用 with transaction() as db，传递同一个 db 给所有子操作。正常退出提交，异常回滚并关闭。失败必须抛异常，禁止在上下文内吞错返回。DDL 隐式提交，与业务事务分离。
- M2 拟由授权存储过程实施跨表检查，调用者开启事务，过程不得自行 COMMIT。写入口共享 [锁协议](business_rules.md)，触发器负责局部校验和审计。冻结协议前不得把 M0 开发账号用于正式服务。
- SQL 依赖为 schema/01 → 02 → 03，随后按对象依赖评审索引、视图、过程、触发器、授权、种子。M0 初始化器只执行前三份文件。已存在表的升级需单独迁移脚本和备份。
- 本地时间暂用上海时区、DATETIME，接口时间明确偏移。每次数据库连接由单次操作持有，无全局共享连接。
