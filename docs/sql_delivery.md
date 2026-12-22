# LabShare 提交版 SQL

仅在独立 MySQL 8.4 空库操作，使用 InnoDB、utf8mb4、东八区。先选择 labshare 数据库。推荐使用支持 DELIMITER 的 MySQL 客户端。五组结构脚本按依赖顺序组合，选择以下一种安装方式。

- 一次导入 labshare_all.sql，包含 01 至 05 的完整内容。
- 或依次执行 01_create_tables、02_create_views、03_create_procedures、04_create_triggers、05_create_indexes 五份 SQL。

## 可选数据和权限

06_insert_test_data.sql 只在新库执行一次，包含档案、仪器、资质、申请人和课题组，不创建登录账号。07_create_roles.sql 需要独立的管理员连接，目标库名为 labshare，须先准备 manager、manager2、tech1、tech2、labshare_web 五个数据库账号。请勿对共享实例执行角色授权。

## 完整系统

如需网页登录和运行实验，请另选全新独立环境，直接按项目 README 执行 python -m scripts.init_database --demo 和 python -m scripts.install_roles。安装器会生成随机口令并安装同一套 SQL，无须再次导入本目录文件。万条历史数据由 python -m scripts.generate_test_data 生成。已有数据库请先查看 docs/migration.md。
