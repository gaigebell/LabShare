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
