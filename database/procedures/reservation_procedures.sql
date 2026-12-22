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
