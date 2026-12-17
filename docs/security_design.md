# 安全设计

- 本地只监听回环地址。真实 .env、测试原始产物不入 Git，不在命令行、异常响应、截图或报告中记录凭据。Compose 初次建卷需要 root 密码。Flask 只读开发用户连接变量，禁止 root 登录业务。
- M0 的 MYSQL_USER 是官方镜像创建的库级开发账号，可执行 DDL。尚无登录鉴权、角色或生产隔离。正式部署前由 A 用独立管理连接创建角色和账号，运行身份与建表身份分离。
- M2 拟按最小权限授予 ls_reader 指定脱敏视图 SELECT，ls_booking 指定预约与执行过程 EXECUTE，ls_ops 指定维护与事件过程 EXECUTE，ls_admin 指定档案和资质过程 EXECUTE。受控 DEFINER 仅获所需权限。禁用基础表直接 DML、DDL、GRANT OPTION 和日志修改。用 SHOW GRANTS 及成功/拒绝双向测试验收。
- 应用角色与数据库角色分别校验。A 实现密码哈希、随机环境密钥、会话过期、HttpOnly/SameSite、HTTPS 下 Secure 和写请求 CSRF 防护。服务端验证角色及记录归属。所有 SQL 值绑定参数，动态标识符白名单，模板保留自动转义。
- 审计由服务端可信身份产生，记录变更及时间，日志不保存密码或原始令牌。数据库约束、受控过程和行锁共同保证业务一致性。
