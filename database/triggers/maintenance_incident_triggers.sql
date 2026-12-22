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
