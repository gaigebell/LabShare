-- 实现责任人：唐林
INSERT IGNORE INTO research_group (id,code,name) VALUES
  (1,'LS-PHYS','材料物理课题组'),(2,'LS-CHEM','分析化学课题组');
INSERT IGNORE INTO applicant (id,applicant_no,name) VALUES
  (1,'S0001','林沐'),(2,'S0002','张辰');
INSERT IGNORE INTO applicant_group (applicant_id,group_id) VALUES (1,1),(2,2);
