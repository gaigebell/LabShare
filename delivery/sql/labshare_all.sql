-- Empty database only. Equivalent to 01 through 05.
-- 01_create_tables.sql
-- schema/01_core.sql
-- 实现责任人：钟启隽
-- 账号、档案与资质

CREATE TABLE IF NOT EXISTS `center` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `supervisor` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    staff_no VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `laboratory` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    center_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (center_id) REFERENCES center (id) ON DELETE RESTRICT,
    supervisor_id BIGINT UNSIGNED NOT NULL UNIQUE,
    FOREIGN KEY (supervisor_id) REFERENCES supervisor (id) ON DELETE RESTRICT,
    code VARCHAR(32) NOT NULL,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (center_id, code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `technician` (
    contact VARCHAR(100) NOT NULL,
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    laboratory_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (laboratory_id) REFERENCES laboratory (id) ON DELETE RESTRICT,
    staff_no VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `instrument_category` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `instrument` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    laboratory_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (laboratory_id) REFERENCES laboratory (id) ON DELETE RESTRICT,
    category_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (category_id) REFERENCES instrument_category (id) ON DELETE RESTRICT,
    asset_no VARCHAR(40) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'AVAILABLE',
    open_time TIME NOT NULL,
    close_time TIME NOT NULL,
    daily_limit_seconds INT UNSIGNED NOT NULL,
    daily_sample_limit INT UNSIGNED NOT NULL,
    CHECK (status IN ('AVAILABLE','IN_USE','FAULT','MAINTENANCE','RETIRED')),
    CHECK (daily_sample_limit > 0),
    CHECK (open_time >= '00:00:00' AND open_time < close_time AND close_time <= '24:00:00'),
    CHECK (daily_limit_seconds BETWEEN 1 AND 86400)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `system_user` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(64) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    role_code VARCHAR(32) NOT NULL,
    supervisor_id BIGINT UNSIGNED UNIQUE,
    technician_id BIGINT UNSIGNED UNIQUE,
    FOREIGN KEY (supervisor_id) REFERENCES supervisor(id) ON DELETE RESTRICT,
    FOREIGN KEY (technician_id) REFERENCES technician(id) ON DELETE RESTRICT,
    CHECK ((role_code='SUPERVISOR' AND supervisor_id IS NOT NULL AND technician_id IS NULL)
        OR (role_code='TECHNICIAN' AND technician_id IS NOT NULL AND supervisor_id IS NULL)),
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `qualification` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    technician_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (technician_id) REFERENCES technician (id) ON DELETE RESTRICT,
    category_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (category_id) REFERENCES instrument_category (id) ON DELETE RESTRICT,
    grade VARCHAR(12) NOT NULL CHECK (grade IN ('初级','中级','高级')),
    valid_from DATETIME NOT NULL,
    valid_until DATETIME NOT NULL,
    UNIQUE (technician_id, category_id),
    CHECK (valid_from < valid_until)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `qualification_audit` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    qualification_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (qualification_id) REFERENCES qualification (id) ON DELETE RESTRICT,
    actor_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (actor_id) REFERENCES system_user (id) ON DELETE RESTRICT,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    old_from DATETIME,
    old_until DATETIME,
    new_from DATETIME NOT NULL,
    new_until DATETIME NOT NULL,
    CHECK ((old_from IS NULL AND old_until IS NULL) OR
           (old_from IS NOT NULL AND old_until IS NOT NULL AND old_from < old_until)),
    CHECK (new_from < new_until)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- schema/02_reservation.sql
-- 实现责任人：唐林
-- 预约和实验，设备固定，分配时指定技术员。实际机时由实际起止推导。

CREATE TABLE IF NOT EXISTS `research_group` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    code VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `applicant` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    applicant_no VARCHAR(32) NOT NULL UNIQUE,
    name VARCHAR(100) NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `applicant_group` (
    applicant_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (applicant_id) REFERENCES applicant (id) ON DELETE RESTRICT,
    group_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (group_id) REFERENCES research_group (id) ON DELETE RESTRICT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (applicant_id, group_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `reservation` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    booking_no VARCHAR(48) NOT NULL UNIQUE,
    applicant_id BIGINT UNSIGNED NOT NULL,
    group_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (applicant_id, group_id)
        REFERENCES applicant_group (applicant_id, group_id) ON DELETE RESTRICT,
    instrument_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    technician_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (technician_id) REFERENCES technician (id) ON DELETE RESTRICT,
    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    start_at DATETIME NOT NULL,
    end_at DATETIME NOT NULL,
    sample_count INT UNSIGNED NOT NULL,
    actual_start DATETIME,
    actual_end DATETIME,
    actual_samples INT UNSIGNED,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_booking_samples CHECK (sample_count > 0),
    CONSTRAINT chk_booking_state CHECK (status IN ('PENDING','ASSIGNED','RUNNING','COMPLETED','CANCELLED')),
    CONSTRAINT chk_booking_execution CHECK (
        (status IN ('PENDING','ASSIGNED','CANCELLED') AND actual_start IS NULL
            AND actual_end IS NULL AND actual_samples IS NULL)
        OR (status = 'RUNNING' AND actual_start IS NOT NULL
            AND actual_end IS NULL AND actual_samples IS NULL)
        OR (status = 'COMPLETED' AND actual_start IS NOT NULL AND actual_end IS NOT NULL
            AND actual_samples IS NOT NULL AND actual_samples > 0)
    ),
    CHECK (start_at < end_at AND DATE(start_at) = DATE(end_at)),
    CHECK (status NOT IN ('ASSIGNED', 'RUNNING', 'COMPLETED') OR technician_id IS NOT NULL),
    CHECK (actual_end IS NULL OR (actual_start IS NOT NULL AND actual_start < actual_end))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- schema/03_maintenance_incident.sql
-- 实现责任人：陈思睿
-- 维护状态由当前时间推导，撤销保留历史。
CREATE TABLE IF NOT EXISTS maintenance (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    instrument_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    start_at DATETIME NOT NULL,
    end_at DATETIME NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'PLANNED',
    reason VARCHAR(500) NOT NULL,
    CHECK (start_at < end_at),
    CHECK (CHAR_LENGTH(TRIM(reason)) > 0),
    CHECK (status IN ('PLANNED','CANCELLED')),
    INDEX ix_maintenance_slot (instrument_id, end_at, start_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS incident (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    instrument_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    reservation_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (reservation_id) REFERENCES reservation (id) ON DELETE RESTRICT,
    technician_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (technician_id) REFERENCES technician (id) ON DELETE RESTRICT,
    reported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description TEXT NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'OPEN',
    resolution TEXT,
    resolved_at DATETIME,
    CHECK (CHAR_LENGTH(TRIM(description)) > 0),
    CHECK ((status = 'OPEN' AND resolved_at IS NULL AND resolution IS NULL) OR
           (status = 'RESOLVED' AND resolved_at IS NOT NULL AND resolved_at >= reported_at
            AND resolution IS NOT NULL AND CHAR_LENGTH(TRIM(resolution)) > 0)),
    INDEX ix_incident_open (instrument_id, status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 事件快照独立于被审计的业务行。资质修改无仪器，异常处理快照无仪器状态对。
CREATE TABLE IF NOT EXISTS history_log (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    instrument_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    actor_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (actor_id) REFERENCES system_user (id) ON DELETE RESTRICT,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    old_status VARCHAR(24) NULL,
    new_status VARCHAR(24) NULL,
    reason VARCHAR(500) NOT NULL,
    source_type VARCHAR(32) NOT NULL DEFAULT 'INSTRUMENT',
    source_id BIGINT UNSIGNED NULL,
    old_data JSON NULL,
    INDEX ix_history_source (source_type, source_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 02_create_views.sql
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

-- 03_create_procedures.sql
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

-- 04_create_triggers.sql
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

-- 05_create_indexes.sql
-- indexes/reservation_indexes.sql
-- 实现责任人：陈思睿
-- 高频查询限定单台仪器及起止日期，保留独立的主键和业务编号唯一约束。
SET @index_sql = IF(EXISTS (
    SELECT 1 FROM information_schema.statistics WHERE table_schema=DATABASE()
    AND table_name='reservation' AND index_name='ix_reservation_slot_c'
), 'DO 0', 'CREATE INDEX ix_reservation_slot_c ON reservation (instrument_id,start_at,end_at)');
PREPARE make_index FROM @index_sql;
EXECUTE make_index;
DEALLOCATE PREPARE make_index;
