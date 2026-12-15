CREATE INDEX IF NOT EXISTS m2_purchase_test ON m2.delivered(purchased);
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*),sum(sales) FROM m2.delivered
WHERE purchased >= timestamp '2018-03-01' AND purchased < timestamp '2018-03-02';
