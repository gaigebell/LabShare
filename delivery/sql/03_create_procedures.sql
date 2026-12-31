-- procedures/operations_procedures.sql
-- 实现责任人：陈思睿
DROP PROCEDURE IF EXISTS check_maintenance;
DROP PROCEDURE IF EXISTS monthly_report;
DELIMITER $$
CREATE PROCEDURE check_maintenance(
    IN p_id BIGINT UNSIGNED, IN p_instrument BIGINT UNSIGNED,
    IN p_start DATETIME, IN p_end DATETIME
)
READS SQL DATA
BEGIN
    IF p_start >= p_end OR p_start < NOW() THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='维护须在将来开始，且开始时间早于结束时间';
    END IF;
    IF EXISTS (SELECT 1 FROM reservation
               WHERE instrument_id=p_instrument AND status IN ('ASSIGNED','RUNNING')
               AND start_at < p_end AND end_at > p_start) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='维护时段与已有预约冲突';
    END IF;
    IF EXISTS (SELECT 1 FROM maintenance
               WHERE instrument_id=p_instrument AND status <> 'CANCELLED'
               AND id <> p_id AND start_at < p_end AND end_at > p_start) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='维护时段与其他维护计划冲突';
    END IF;
END$$

-- 按实际开始时间归属完成单。三张事实表先独立聚合，避免 1 单 2 事件导致重复计时。
CREATE PROCEDURE monthly_report(IN p_lab BIGINT UNSIGNED, IN p_month DATE)
READS SQL DATA
BEGIN
    DECLARE d1, d2 DATE;
    SET d1 = DATE_FORMAT(p_month, '%Y-%m-01');
    SET d2 = d1 + INTERVAL 1 MONTH;
    WITH completed AS (
        SELECT instrument_id, COUNT(*) AS tasks,
               SUM(TIMESTAMPDIFF(SECOND,actual_start,actual_end)) AS used
        FROM reservation
        WHERE status='COMPLETED' AND actual_start >= d1 AND actual_start < d2
        GROUP BY instrument_id
    ), incidents AS (
        SELECT instrument_id, COUNT(*) AS events FROM incident
        WHERE reported_at >= d1 AND reported_at < d2 GROUP BY instrument_id
    ), plans AS (
        SELECT instrument_id, COUNT(*) AS plans FROM maintenance
        WHERE status <> 'CANCELLED' AND start_at >= d1 AND start_at < d2
        GROUP BY instrument_id
    ), per_device AS (
        SELECT i.id, i.asset_no, i.name,
               COALESCE(c.tasks,0) AS completed_count, COALESCE(c.used,0) AS used_seconds,
               LEAST(i.daily_limit_seconds,TIME_TO_SEC(i.close_time)-TIME_TO_SEC(i.open_time))
                    * DATEDIFF(d2,d1) AS capacity_seconds,
               COALESCE(e.events,0) AS incident_count, COALESCE(m.plans,0) AS maintenance_count
        FROM instrument i
        LEFT JOIN completed c ON i.id=c.instrument_id
        LEFT JOIN incidents e ON i.id=e.instrument_id
        LEFT JOIN plans m ON i.id=m.instrument_id
        WHERE i.laboratory_id=p_lab
    )
    SELECT p.*, ROUND(100 * used_seconds / NULLIF(capacity_seconds,0),4) AS utilization,
           SUM(completed_count) OVER () AS total_completed,
           SUM(incident_count) OVER () AS total_incidents,
           SUM(maintenance_count) OVER () AS total_maintenance
    FROM per_device p ORDER BY p.asset_no;
END$$
DELIMITER ;

-- procedures/reservation_procedures.sql
-- 实现责任人：唐林
-- 所有动作遵循同一锁顺序。由外层 READ COMMITTED 事务提交或回滚。
DROP PROCEDURE IF EXISTS sp_booking_action;
DELIMITER $$
CREATE PROCEDURE sp_booking_action(
    IN p_lab BIGINT UNSIGNED, IN p_id BIGINT UNSIGNED, IN p_action VARCHAR(12),
    IN p_technician BIGINT UNSIGNED, IN p_samples INT UNSIGNED
)
BEGIN
    DECLARE v_instrument, v_tech, v_found, v_locked BIGINT UNSIGNED;
    DECLARE v_state VARCHAR(24);
    SELECT instrument_id, technician_id INTO v_instrument, v_tech
      FROM reservation WHERE id=p_id;
    SELECT id INTO v_found FROM instrument
      WHERE id=v_instrument AND laboratory_id=p_lab FOR UPDATE;
    IF v_found IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预约不存在或不属于本实验室';
    END IF;
    IF p_action='assign' THEN
        SET v_tech=p_technician;
    END IF;
    IF v_tech IS NOT NULL THEN
        SELECT id INTO v_locked FROM technician
          WHERE id=v_tech AND laboratory_id=p_lab FOR UPDATE;
        IF v_locked IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='技术员不属于本实验室';
        END IF;
    END IF;
    SELECT status INTO v_state FROM reservation
      WHERE id=p_id AND instrument_id=v_instrument
        AND (p_action='assign' OR technician_id <=> v_tech) FOR UPDATE;
    IF v_state IS NULL THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='预约已变更，请重新加载';
    END IF;

    CASE p_action
        WHEN 'assign' THEN
            UPDATE reservation SET technician_id=p_technician,status='ASSIGNED' WHERE id=p_id;
        WHEN 'cancel' THEN
            UPDATE reservation SET status='CANCELLED' WHERE id=p_id;
        WHEN 'start' THEN
            UPDATE reservation SET status='RUNNING',actual_start=NOW() WHERE id=p_id;
        WHEN 'complete' THEN
            UPDATE reservation SET status='COMPLETED',actual_end=NOW(),actual_samples=p_samples WHERE id=p_id;
        ELSE
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='不支持的预约操作';
    END CASE;
END$$
DELIMITER ;
