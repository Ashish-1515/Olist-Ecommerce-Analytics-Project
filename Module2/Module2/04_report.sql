-- Export this single result to CSV. Inspect all rows in the detailed output.
WITH first_rows AS (SELECT DISTINCT ON(id) *,count(*) OVER(PARTITION BY id) AS rows_returned FROM m2.results ORDER BY id,seq)
SELECT n AS query_number,question,logic,coalesce(rows_returned,0) rows_returned,
CASE WHEN id IS NULL THEN 'No qualifying rows. Check filters and coverage.' ELSE
(SELECT string_agg(key||' = '||coalesce(value,'unknown'),', ' ORDER BY key) FROM jsonb_each_text(output)) END first_result,
interpretation AS decision_to_consider
FROM generate_series(1,28) n LEFT JOIN first_rows ON id=n ORDER BY n;