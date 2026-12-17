-- Member C · 维护、异常和仪器状态日志（D05、D06）。M0 草案，只新建缺失表。

CREATE TABLE IF NOT EXISTS `maintenance` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    instrument_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    start_at DATETIME NOT NULL,
    end_at DATETIME NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'PLANNED',
    reason VARCHAR(500) NOT NULL,
    CHECK (start_at < end_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `incident` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    instrument_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    technician_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (technician_id) REFERENCES technician (id) ON DELETE RESTRICT,
    reported_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    description TEXT NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'OPEN',
    resolution TEXT,
    resolved_at DATETIME,
    CHECK (resolved_at IS NULL OR resolved_at >= reported_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `history_log` (
    id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    instrument_id BIGINT UNSIGNED NOT NULL,
    FOREIGN KEY (instrument_id) REFERENCES instrument (id) ON DELETE RESTRICT,
    actor_id BIGINT UNSIGNED NULL,
    FOREIGN KEY (actor_id) REFERENCES system_user (id) ON DELETE RESTRICT,
    changed_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    old_status VARCHAR(24) NOT NULL,
    new_status VARCHAR(24) NOT NULL,
    reason VARCHAR(500) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
