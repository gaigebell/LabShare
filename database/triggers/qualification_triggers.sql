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
