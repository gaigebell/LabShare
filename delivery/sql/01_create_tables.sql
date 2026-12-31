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
