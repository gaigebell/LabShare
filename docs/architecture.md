# 系统架构

浏览器（Jinja HTML、Bootstrap、独立 JS，报表引入 Chart.js）→ Flask create_app → 九个 Blueprint → 各自服务包 → MySQL Connector/Python → MySQL 8.4 InnoDB。单体应用在主机运行，Compose 仅托管数据库。无 ORM。

- /health 验证应用存活，/health/db 独立取连接执行参数化 SELECT。模块导入和页面渲染无需数据库。路由解析输入并序列化，异常统一交给 app/api.py。
- 查询使用 connection() 和 with db.cursor()，值均通过 %s 和参数元组绑定。列名、排序方向等不可绑定标识符只能来自代码白名单。结构脚本只接受仓库中受审 SQL。
- 写服务在最外层使用 with transaction() as db，传递同一个 db 给所有子操作。正常退出提交，异常回滚并关闭。失败必须抛异常，禁止在上下文内吞错返回。DDL 隐式提交，与业务事务分离。
- 预约更新经过 sp_booking_action，维护触发器调用 check_maintenance，统计调用 monthly_report。连接显式指定 READ COMMITTED 与 @actor_id。
- 初始化顺序和独立角色安装命令见 [README](../README.md)。业务时间按北京时间保存。
