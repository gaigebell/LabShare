-- seed/master_data.sql
-- 实现责任人：钟启隽
INSERT INTO center(id,code,name) VALUES(1,'SCI','公共实验中心');
INSERT INTO supervisor(id,staff_no,name) VALUES(1,'S001','一室主管'),(2,'S002','二室主管');
INSERT INTO laboratory(id,center_id,supervisor_id,code,name) VALUES(1,1,1,'EM','电镜实验室'),(2,1,2,'SP','光谱实验室');
INSERT INTO instrument_category(id,code,name) VALUES(1,'EM','电子显微镜'),(2,'SP','光谱仪');
INSERT INTO technician(id,laboratory_id,staff_no,name,contact) VALUES
 (1,1,'T001','林一','分机 101'),(2,1,'T002','沈二','分机 102'),
 (3,1,'T003','吴三','分机 103'),(4,2,'T004','叶四','分机 201');
INSERT INTO instrument(id,laboratory_id,category_id,asset_no,name,open_time,close_time,daily_limit_seconds,daily_sample_limit)
 SELECT n,IF(n=5,2,1),1,CONCAT('EM-000',n),CONCAT('扫描电镜 ',n,' 号'),'00:00','23:59:59',28800,100
 FROM (SELECT 1 n UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5) demo;
INSERT INTO qualification(technician_id,category_id,grade,valid_from,valid_until)
 SELECT id,1,'中级',CURDATE()-INTERVAL 3 YEAR,CURDATE()+INTERVAL 3 YEAR FROM technician WHERE id IN (1,2,4);
INSERT INTO qualification(technician_id,category_id,grade,valid_from,valid_until)
 VALUES (2,2,'高级',CURDATE()-INTERVAL 1 YEAR,CURDATE()+INTERVAL 15 DAY);

-- seed/reservation_data.sql
-- 实现责任人：唐林
INSERT IGNORE INTO research_group (id,code,name) VALUES
  (1,'LS-PHYS','材料物理课题组'),(2,'LS-CHEM','分析化学课题组');
INSERT IGNORE INTO applicant (id,applicant_no,name) VALUES
  (1,'S0001','林沐'),(2,'S0002','张辰');
INSERT IGNORE INTO applicant_group (applicant_id,group_id) VALUES (1,1),(2,2);
