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
