-- permissions/roles.sql
-- 实现责任人：钟启隽
-- Run by the installer only in the dedicated labshare instance.
CREATE ROLE IF NOT EXISTS 'ls_technician','ls_supervisor','ls_web';
GRANT SELECT ON labshare.v_my_profile TO 'ls_technician';
GRANT SELECT ON labshare.v_lab_roster TO 'ls_supervisor';
GRANT SELECT ON labshare.* TO 'ls_web';
GRANT INSERT,UPDATE ON labshare.technician TO 'ls_web';
GRANT INSERT,UPDATE ON labshare.instrument TO 'ls_web';
GRANT INSERT,UPDATE ON labshare.qualification TO 'ls_web';
GRANT INSERT,UPDATE ON labshare.maintenance TO 'ls_web';
GRANT INSERT,UPDATE ON labshare.incident TO 'ls_web';
GRANT INSERT ON labshare.reservation TO 'ls_web';
GRANT EXECUTE ON PROCEDURE labshare.sp_booking_action TO 'ls_web';
GRANT EXECUTE ON PROCEDURE labshare.monthly_report TO 'ls_web';
GRANT 'ls_technician' TO 'tech1'@'%', 'tech2'@'%';
GRANT 'ls_supervisor' TO 'manager'@'%', 'manager2'@'%';
GRANT 'ls_web' TO 'labshare_web'@'%';
SET DEFAULT ROLE ALL TO 'tech1'@'%', 'tech2'@'%', 'manager'@'%', 'manager2'@'%', 'labshare_web'@'%';
