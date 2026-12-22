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
