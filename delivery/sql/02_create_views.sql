-- views/identity_views.sql
-- 实现责任人：钟启隽
CREATE OR REPLACE VIEW v_expiring AS
 SELECT q.*,t.name,t.staff_no,t.laboratory_id FROM qualification q JOIN technician t ON t.id=q.technician_id
 WHERE t.is_active=1 AND q.valid_until BETWEEN NOW() AND NOW()+INTERVAL 30 DAY;
CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_my_profile AS
 SELECT t.id,t.name,t.staff_no,t.contact,t.laboratory_id,q.grade,q.valid_from,q.valid_until,c.name AS category
 FROM system_user u JOIN technician t ON t.id=u.technician_id
 LEFT JOIN qualification q ON q.technician_id=t.id LEFT JOIN instrument_category c ON c.id=q.category_id
 WHERE u.username=SUBSTRING_INDEX(USER(),'@',1) AND u.is_active AND t.is_active;

CREATE OR REPLACE SQL SECURITY DEFINER VIEW v_lab_roster AS
 SELECT t.id,t.staff_no,t.name,t.contact,t.laboratory_id,t.is_active
 FROM technician t JOIN laboratory l ON l.id=t.laboratory_id
 JOIN system_user u ON u.supervisor_id=l.supervisor_id
 JOIN supervisor s ON s.id=l.supervisor_id
 WHERE u.username=SUBSTRING_INDEX(USER(),'@',1) AND u.is_active AND s.is_active AND l.is_active;

-- views/resource_views.sql
-- 实现责任人：陈思睿
-- 到点即生效，无需后台轮询或事件调度器。
CREATE OR REPLACE VIEW v_maintenance AS
SELECT m.*, CASE
    WHEN m.status = 'CANCELLED' THEN 'CANCELLED'
    WHEN m.end_at <= NOW() THEN 'DONE'
    WHEN m.start_at <= NOW() THEN 'ACTIVE'
    ELSE 'PLANNED' END AS phase
FROM maintenance m;

CREATE OR REPLACE VIEW v_instrument_state AS
SELECT i.*, CASE
    WHEN i.status IN ('FAULT','RETIRED') THEN i.status
    WHEN EXISTS (SELECT 1 FROM v_maintenance m
                 WHERE m.instrument_id=i.id AND m.phase='ACTIVE') THEN 'MAINTENANCE'
    ELSE i.status END AS current_status
FROM instrument i;
