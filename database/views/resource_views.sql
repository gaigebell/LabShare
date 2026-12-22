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
