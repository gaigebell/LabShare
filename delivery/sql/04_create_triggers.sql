-- triggers/maintenance_incident_triggers.sql
-- 实现责任人：陈思睿
DROP TRIGGER IF EXISTS maintenance_insert;
DROP TRIGGER IF EXISTS maintenance_update;
DROP TRIGGER IF EXISTS incident_validate;
DROP TRIGGER IF EXISTS incident_fault;
DROP TRIGGER IF EXISTS incident_resolve;
DROP TRIGGER IF EXISTS incident_restore;
DROP TRIGGER IF EXISTS instrument_history;
DELIMITER $$
CREATE TRIGGER maintenance_insert BEFORE INSERT ON maintenance FOR EACH ROW
BEGIN
    IF NEW.status <> 'PLANNED' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='新维护计划应为待维护';
    END IF;
    CALL check_maintenance(0, NEW.instrument_id, NEW.start_at, NEW.end_at);
END$$

CREATE TRIGGER maintenance_update BEFORE UPDATE ON maintenance FOR EACH ROW
BEGIN
    IF OLD.status='CANCELLED' OR OLD.start_at <= NOW() OR NEW.instrument_id <> OLD.instrument_id THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仅可修改或撤销本仪器尚未开始的有效计划';
    END IF;
    IF NEW.status='CANCELLED' THEN
        IF NEW.start_at <> OLD.start_at OR NEW.end_at <> OLD.end_at OR NEW.reason <> OLD.reason THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='撤销时不能更改计划';
        END IF;
    ELSE
        CALL check_maintenance(OLD.id, NEW.instrument_id, NEW.start_at, NEW.end_at);
    END IF;
END$$

CREATE TRIGGER incident_validate BEFORE INSERT ON incident FOR EACH ROW
BEGIN
    IF NEW.reported_at > NOW() OR NEW.status <> 'OPEN' THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='请以未处理状态登记已发生的异常';
    END IF;
    IF NEW.reservation_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM reservation WHERE id=NEW.reservation_id AND instrument_id=NEW.instrument_id
        AND status IN ('ASSIGNED','RUNNING','COMPLETED')
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='异常关联的预约单与仪器不符或尚未分配';
    END IF;
    IF NEW.technician_id IS NOT NULL AND NOT EXISTS (
        SELECT 1 FROM instrument i JOIN technician t ON t.laboratory_id=i.laboratory_id
        WHERE t.id=NEW.technician_id AND i.id=NEW.instrument_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='异常责任人员不属于本实验室';
    END IF;
    IF EXISTS (SELECT 1 FROM instrument WHERE id=NEW.instrument_id AND status='RETIRED') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仪器已报废';
    END IF;
END$$

CREATE TRIGGER incident_fault AFTER INSERT ON incident FOR EACH ROW
BEGIN
    UPDATE instrument SET status='FAULT' WHERE id=NEW.instrument_id;
END$$

CREATE TRIGGER incident_resolve BEFORE UPDATE ON incident FOR EACH ROW
BEGIN
    IF OLD.status <> 'OPEN' OR NEW.status <> 'RESOLVED'
        OR NEW.instrument_id <> OLD.instrument_id OR NEW.reported_at <> OLD.reported_at
        OR NOT (NEW.reservation_id <=> OLD.reservation_id)
        OR NOT (NEW.technician_id <=> OLD.technician_id) OR NEW.description <> OLD.description THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能处理尚未结案的异常，原始记录不可改写';
    END IF;
    SET NEW.resolved_at=NOW();
    INSERT INTO history_log (instrument_id,actor_id,reason,source_type,source_id,old_data)
    VALUES (OLD.instrument_id,NULLIF(@actor_id,0),'异常处理','INCIDENT',OLD.id,
        JSON_OBJECT('id',OLD.id,'instrument_id',OLD.instrument_id,'reservation_id',OLD.reservation_id,
                    'technician_id',OLD.technician_id,'reported_at',OLD.reported_at,
                    'description',OLD.description,'status',OLD.status,
                    'resolution',OLD.resolution,'resolved_at',OLD.resolved_at));
END$$

CREATE TRIGGER incident_restore AFTER UPDATE ON incident FOR EACH ROW
BEGIN
    IF NOT EXISTS (SELECT 1 FROM incident WHERE instrument_id=NEW.instrument_id AND status='OPEN') THEN
        UPDATE instrument SET status=IF(EXISTS (
            SELECT 1 FROM reservation WHERE instrument_id=NEW.instrument_id AND status='RUNNING'
        ),'IN_USE','AVAILABLE') WHERE id=NEW.instrument_id;
    END IF;
END$$

CREATE TRIGGER instrument_history AFTER UPDATE ON instrument FOR EACH ROW
BEGIN
    IF OLD.status <> NEW.status THEN
        INSERT INTO history_log (instrument_id,source_id,actor_id,old_status,new_status,reason)
        VALUES (NEW.id,NEW.id,NULLIF(@actor_id,0),OLD.status,NEW.status,'仪器状态变更');
    END IF;
END$$
DELIMITER ;

-- triggers/qualification_triggers.sql
-- 实现责任人：钟启隽
DROP TRIGGER IF EXISTS audit_qualification;
DELIMITER $$
CREATE TRIGGER audit_qualification AFTER UPDATE ON qualification FOR EACH ROW
BEGIN
 INSERT INTO history_log(actor_id,source_type,source_id,reason,old_data)
 VALUES(@actor_id,'QUALIFICATION',OLD.id,'资质变更',JSON_OBJECT(
 'id',OLD.id,'technician_id',OLD.technician_id,'category_id',OLD.category_id,
 'grade',OLD.grade,'valid_from',OLD.valid_from,'valid_until',OLD.valid_until));
 IF @actor_id IS NOT NULL THEN
  INSERT INTO qualification_audit(qualification_id,actor_id,old_from,old_until,new_from,new_until)
  VALUES(OLD.id,@actor_id,OLD.valid_from,OLD.valid_until,NEW.valid_from,NEW.valid_until);
 END IF;
END$$
DELIMITER ;

-- triggers/reservation_triggers.sql
-- 实现责任人：唐林
DROP TRIGGER IF EXISTS bi_reservation;
DROP TRIGGER IF EXISTS bu_reservation;
DROP TRIGGER IF EXISTS au_reservation;
DELIMITER $$
CREATE TRIGGER bi_reservation BEFORE INSERT ON reservation FOR EACH ROW
create_request: BEGIN
    -- 仅独立开发库的历史测试批次允许写入已结束的事实，不能插入活动预约。
    IF COALESCE(@labshare_history,0)=1 AND NEW.status='COMPLETED'
       AND NEW.end_at < NOW() AND NEW.actual_end < NOW() THEN
        LEAVE create_request;
    END IF;
    IF NEW.status <> 'PENDING' OR NEW.technician_id IS NOT NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能从待分配状态创建预约';
    END IF;
    IF NEW.start_at < NOW() OR NEW.start_at >= NEW.end_at
       OR DATE(NEW.start_at) <> DATE(NEW.end_at) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预约起止须在同一天且不得早于当前时间';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM instrument i WHERE i.id=NEW.instrument_id
          AND i.status IN ('AVAILABLE','IN_USE')
          AND TIME(NEW.start_at)>=i.open_time AND TIME(NEW.end_at)<=i.close_time
    ) OR EXISTS (
        SELECT 1 FROM maintenance m WHERE m.instrument_id=NEW.instrument_id
          AND m.status<>'CANCELLED' AND m.start_at<=NOW() AND m.end_at>NOW()
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仪器不可用或预约超出开放时间';
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM applicant_group ag JOIN applicant a ON a.id=ag.applicant_id
          JOIN research_group g ON g.id=ag.group_id
         WHERE ag.applicant_id=NEW.applicant_id AND ag.group_id=NEW.group_id
           AND ag.is_active AND a.is_active AND g.is_active
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='申请人或课题组关系无效';
    END IF;
END$$

CREATE TRIGGER bu_reservation BEFORE UPDATE ON reservation FOR EACH ROW
BEGIN
    DECLARE v_seconds, v_samples BIGINT;
    DECLARE v_state VARCHAR(24);
    IF NEW.id<>OLD.id OR NEW.instrument_id<>OLD.instrument_id
       OR NEW.applicant_id<>OLD.applicant_id OR NEW.group_id<>OLD.group_id
       OR NEW.booking_no<>OLD.booking_no OR NEW.created_at<>OLD.created_at
       OR NEW.start_at<>OLD.start_at OR NEW.end_at<>OLD.end_at
       OR NEW.sample_count<>OLD.sample_count
       OR (NEW.status<>'ASSIGNED' AND NOT (NEW.technician_id <=> OLD.technician_id)) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预约基础信息不可直接变更，请取消后重建';
    END IF;
    IF NOT ((OLD.status='PENDING' AND NEW.status IN ('ASSIGNED','CANCELLED'))
         OR (OLD.status='ASSIGNED' AND NEW.status IN ('RUNNING','CANCELLED'))
         OR (OLD.status='RUNNING' AND NEW.status='COMPLETED')) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='不允许的预约状态变更';
    END IF;
    SELECT status,daily_limit_seconds,daily_sample_limit INTO v_state,v_seconds,v_samples
      FROM instrument WHERE id=NEW.instrument_id;
    IF NEW.status='ASSIGNED' AND NEW.start_at<NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='不能分配过去时段的预约';
    END IF;
    IF NEW.status='RUNNING' AND (NOW()<NEW.start_at OR NOW()>=NEW.end_at
          OR NOT (NEW.actual_start <=> NOW()) OR v_state<>'AVAILABLE') THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='只能在预约时段内对空闲仪器登记开始';
    END IF;
    IF NEW.status='COMPLETED' THEN
        IF v_state<>'IN_USE' THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仪器须处于使用中，请先处理异常';
        END IF;
        IF NOT (NEW.actual_start <=> OLD.actual_start) OR NOT (NEW.actual_end <=> NOW())
           OR NEW.actual_end<=NEW.actual_start OR COALESCE(NEW.actual_samples,0)=0 THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='实际用时和处理样品数须大于零';
        END IF;
    END IF;
    IF NEW.status IN ('ASSIGNED','RUNNING') THEN
        IF v_state NOT IN ('AVAILABLE','IN_USE') OR NOT EXISTS (
            SELECT 1 FROM instrument i WHERE i.id=NEW.instrument_id
              AND TIME(NEW.start_at)>=i.open_time AND TIME(NEW.end_at)<=i.close_time
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仪器不可用或预约超出开放时间';
        END IF;
        IF NOT EXISTS (
            SELECT 1 FROM technician t JOIN qualification q ON q.technician_id=t.id
              JOIN instrument i ON i.category_id=q.category_id AND i.laboratory_id=t.laboratory_id
             WHERE i.id=NEW.instrument_id AND t.id=NEW.technician_id AND t.is_active
               AND q.valid_from<=NEW.start_at AND q.valid_until>=NEW.end_at
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='技术员须在本实验室且资质覆盖整个预约时段';
        END IF;
        IF EXISTS (
            SELECT 1 FROM maintenance m WHERE m.instrument_id=NEW.instrument_id
              AND m.status<>'CANCELLED' AND
              ((m.start_at<NEW.end_at AND m.end_at>NEW.start_at)
               OR (m.start_at<=NOW() AND m.end_at>NOW()))
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='仪器维护中或与维护计划冲突';
        END IF;
        IF EXISTS (
            SELECT 1 FROM reservation r WHERE r.instrument_id=NEW.instrument_id
              AND r.status IN ('ASSIGNED','RUNNING') AND r.id<>NEW.id
              AND r.start_at<NEW.end_at AND r.end_at>NEW.start_at
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预约时段冲突';
        END IF;
        IF EXISTS (
            SELECT 1 FROM reservation r WHERE r.technician_id=NEW.technician_id
              AND r.status IN ('ASSIGNED','RUNNING') AND r.id<>NEW.id
              AND ((r.start_at<NEW.end_at AND r.end_at>NEW.start_at)
                   OR (NEW.status='RUNNING' AND r.status='RUNNING'))
        ) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='技术员排班冲突';
        END IF;
        -- 已完成的单仍消耗当日计划额度，不继续占用时段。
        SELECT v_seconds - COALESCE(SUM(TIMESTAMPDIFF(SECOND,r.start_at,r.end_at)),0),
               v_samples - COALESCE(SUM(r.sample_count),0)
          INTO v_seconds,v_samples FROM reservation r
         WHERE r.instrument_id=NEW.instrument_id AND r.id<>NEW.id
           AND r.status IN ('ASSIGNED','RUNNING','COMPLETED')
           AND r.start_at>=DATE(NEW.start_at) AND r.start_at<DATE(NEW.start_at)+INTERVAL 1 DAY;
        IF v_seconds<TIMESTAMPDIFF(SECOND,NEW.start_at,NEW.end_at) THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='超出单日最大机时';
        END IF;
        IF v_samples<NEW.sample_count THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='超出单日最大样品数';
        END IF;
    END IF;
END$$

CREATE TRIGGER au_reservation AFTER UPDATE ON reservation FOR EACH ROW
BEGIN
    IF NEW.status='RUNNING' THEN
        UPDATE instrument SET status='IN_USE' WHERE id=NEW.instrument_id;
    ELSEIF NEW.status='COMPLETED' THEN
        UPDATE instrument SET status='AVAILABLE' WHERE id=NEW.instrument_id;
    END IF;
END$$
DELIMITER ;
