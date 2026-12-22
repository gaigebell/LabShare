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
