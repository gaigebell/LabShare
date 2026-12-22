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
