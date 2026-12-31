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
