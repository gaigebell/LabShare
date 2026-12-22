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
