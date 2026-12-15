DROP INDEX IF EXISTS m2.m2_purchase_test;
ANALYZE m2.delivered;
EXPLAIN (ANALYZE, BUFFERS)
SELECT count(*),sum(sales) FROM m2.delivered
WHERE purchased >= timestamp '2018-03-01' AND purchased < timestamp '2018-03-02';
