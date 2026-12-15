BEGIN;
SET LOCAL search_path=m2,public;
CREATE TABLE IF NOT EXISTS results(id int,question text,logic text,interpretation text,seq bigint,output jsonb);
TRUNCATE m2.results;

-- Q01 | Monthly sales
-- Sum delivered items by purchase month, including gaps
-- Check volume alongside sales before changing targets
INSERT INTO results
SELECT 1,'Monthly sales','Sum delivered items by purchase month, including gaps','Check volume alongside sales before changing targets',row_number() over(),to_jsonb(x)
FROM (
  SELECT period,n,revenue,round(revenue/nullif(n,0),2) avg_basket FROM months ORDER BY period DESC
) x;

-- Q02 | Monthly growth
-- Compare consecutive months using LAG and LEAD
-- Inspect reversals and exclude partial months from decisions
INSERT INTO results
SELECT 2,'Monthly growth','Compare consecutive months using LAG and LEAD','Inspect reversals and exclude partial months from decisions',row_number() over(),to_jsonb(x)
FROM (
  WITH x AS (SELECT *,lag(revenue) over w prev,lead(revenue) over w following FROM months WINDOW w AS (ORDER BY period)) SELECT period,revenue,prev,following,round(100*(revenue-prev)/nullif(prev,0),2) growth_pct FROM x ORDER BY period DESC
) x;

-- Q03 | Quarterly performance
-- Group calendar months by quarter
-- Compare quarters with three complete months
INSERT INTO results
SELECT 3,'Quarterly performance','Group calendar months by quarter','Compare quarters with three complete months',row_number() over(),to_jsonb(x)
FROM (
  SELECT date_trunc('quarter',period)::date quarter_start,count(*) months_seen,sum(revenue) sales,sum(n) orders FROM months GROUP BY 1 ORDER BY 1 DESC
) x;

-- Q04 | Year over year
-- Compare the same month twelve periods earlier on a continuous calendar
-- Use matched months to reduce seasonal distortion
INSERT INTO results
SELECT 4,'Year over year','Compare the same month twelve periods earlier on a continuous calendar','Use matched months to reduce seasonal distortion',row_number() over(),to_jsonb(x)
FROM (
  WITH x AS (SELECT *,lag(revenue,12) OVER(ORDER BY period) prior FROM months) SELECT period,revenue,prior,round(100*(revenue-prior)/nullif(prior,0),2) yoy_pct FROM x WHERE prior IS NOT NULL ORDER BY 1 DESC
) x;

-- Q05 | Year to date
-- Accumulate sales within year in date order
-- Track progress only through comparable cutoffs
INSERT INTO results
SELECT 5,'Year to date','Accumulate sales within year in date order','Track progress only through comparable cutoffs',row_number() over(),to_jsonb(x)
FROM (
  SELECT period,sum(revenue) OVER(PARTITION BY extract(year FROM period) ORDER BY period ROWS UNBOUNDED PRECEDING) ytd FROM months ORDER BY 1 DESC
) x;

-- Q06 | Category leaders
-- Rank category item sales and share of all delivered sales
-- Prioritize high share categories for availability reviews
INSERT INTO results
SELECT 6,'Category leaders','Rank category item sales and share of all delivered sales','Prioritize high share categories for availability reviews',row_number() over(),to_jsonb(x)
FROM (
  SELECT category,sum(amount) sales,rank() OVER(ORDER BY sum(amount) DESC) position,round(100*sum(amount)/sum(sum(amount)) over(),2) share_pct FROM lines JOIN delivered USING(order_id) GROUP BY 1 ORDER BY sales DESC,1
) x;

-- Q07 | Category basket
-- Divide category revenue by distinct orders containing it
-- High basket values can reflect price or quantity
INSERT INTO results
SELECT 7,'Category basket','Divide category revenue by distinct orders containing it','High basket values can reflect price or quantity',row_number() over(),to_jsonb(x)
FROM (
  SELECT category,count(DISTINCT order_id) orders,round(sum(amount)/count(DISTINCT order_id),2) basket FROM lines JOIN delivered USING(order_id) GROUP BY 1 ORDER BY basket DESC,1
) x;

-- Q08 | Seller extremes
-- Dense rank sellers by item sales among those with 20 delivered orders
-- Compare both ends within this volume threshold and check tenure
INSERT INTO results
SELECT 8,'Seller extremes','Dense rank sellers by item sales among those with 20 delivered orders','Compare both ends within this volume threshold and check tenure',row_number() over(),to_jsonb(x)
FROM (
  WITH s AS (SELECT seller_id,count(DISTINCT order_id) orders,sum(amount) sales FROM lines JOIN delivered USING(order_id) GROUP BY 1 HAVING count(DISTINCT order_id)>=20), r AS (SELECT *,dense_rank() over(order by sales desc) best,dense_rank() over(order by sales) weakest FROM s) SELECT * FROM r WHERE best<=10 OR weakest<=10 ORDER BY sales DESC,seller_id
) x;

-- Q09 | Seller service
-- Deduplicate seller and order pairs then measure late share
-- Investigate logistics before assigning blame to sellers
INSERT INTO results
SELECT 9,'Seller service','Deduplicate seller and order pairs then measure late share','Investigate logistics before assigning blame to sellers',row_number() over(),to_jsonb(x)
FROM (
  SELECT seller_id,count(*) measured,round(100*avg((delay>0)::int),2) late_pct,round(avg(score),2) rating FROM (SELECT DISTINCT seller_id,order_id FROM lines) s JOIN delivered USING(order_id) WHERE delay IS NOT NULL GROUP BY 1 HAVING count(*)>=20 ORDER BY late_pct DESC,1 LIMIT 20
) x;

-- Q10 | Repeat purchase
-- Count buyers with two or more orders over all delivered buyers
-- Use the observed repeat share as a retention baseline
INSERT INTO results
SELECT 10,'Repeat purchase','Count buyers with two or more orders over all delivered buyers','Use the observed repeat share as a retention baseline',row_number() over(),to_jsonb(x)
FROM (
  WITH b AS (SELECT buyer,count(*) n FROM delivered GROUP BY 1) SELECT count(*) buyers,count(*) FILTER(WHERE n>1) repeaters,round(100*avg((n>1)::int),2) repeat_pct FROM b
) x;

-- Q11 | Spend by frequency
-- Group buyer totals by purchase frequency
-- Compare observed spend without projecting lifetime value
INSERT INTO results
SELECT 11,'Spend by frequency','Group buyer totals by purchase frequency','Compare observed spend without projecting lifetime value',row_number() over(),to_jsonb(x)
FROM (
  SELECT least(n,4) orders_capped_at_four,count(*) buyers,round(avg(total),2) mean_spend,sum(total) sales FROM (SELECT buyer,count(*) n,sum(sales) total FROM delivered GROUP BY 1) b GROUP BY 1 ORDER BY 1
) x;

-- Q12 | Time to second purchase
-- Sequence purchases and measure the first gap in days
-- Use the median to time a reminder experiment for returning buyers
INSERT INTO results
SELECT 12,'Time to second purchase','Sequence purchases and measure the first gap in days','Use the median to time a reminder experiment for returning buyers',row_number() over(),to_jsonb(x)
FROM (
  WITH x AS (SELECT buyer,purchased,lead(purchased) over w nxt,row_number() over w seq FROM delivered WINDOW w AS (PARTITION BY buyer ORDER BY purchased,order_id)) SELECT count(*) repeaters,percentile_cont(0.5) within group(order by nxt::date-purchased::date) median_days FROM x WHERE seq=1 AND nxt IS NOT NULL
) x;

-- Q13 | Cohort retention
-- Cross cohort sizes with months 0 to 6 then left join distinct active buyers and exclude last month
-- Compare equal ages and retain zero activity cells
INSERT INTO results
SELECT 13,'Cohort retention','Cross cohort sizes with months 0 to 6 then left join distinct active buyers and exclude last month','Compare equal ages and retain zero activity cells',row_number() over(),to_jsonb(x)
FROM (
  WITH c AS (SELECT cohort,count(*) base FROM activity WHERE cohort=mon GROUP BY 1) SELECT c.cohort,k age_months,base,count(a.buyer) active,round(100.0*count(a.buyer)/base,2) retained_pct FROM c CROSS JOIN generate_series(0,6) k LEFT JOIN activity a ON a.cohort=c.cohort AND a.mon=c.cohort+k*interval '1 month' WHERE c.cohort+k*interval '1 month'<(SELECT max(mon) FROM delivered) GROUP BY 1,2,3 ORDER BY 1,2
) x;

-- Q14 | Best next month cohorts
-- Rank mature cohorts of at least 100 buyers by month one activity
-- Test what differed in acquisition for high retention cohorts
INSERT INTO results
SELECT 14,'Best next month cohorts','Rank mature cohorts of at least 100 buyers by month one activity','Test what differed in acquisition for high retention cohorts',row_number() over(),to_jsonb(x)
FROM (
  SELECT cohort,count(*) FILTER(WHERE mon=cohort) base,count(*) FILTER(WHERE mon>cohort) returning_buyers,round(100.0*count(*) FILTER(WHERE mon>cohort)/count(*) FILTER(WHERE mon=cohort),2) m1_pct FROM activity WHERE mon<=cohort+interval '1 month' AND cohort+interval '1 month'<(SELECT max(mon) FROM delivered) GROUP BY 1 HAVING count(*) FILTER(WHERE mon=cohort)>=100 ORDER BY m1_pct DESC,1
) x;

-- Q15 | Payment mix
-- Sum actual payment entries by method
-- Use paid amounts for settlement workload and avoid adding distinct order counts across methods
INSERT INTO results
SELECT 15,'Payment mix','Sum actual payment entries by method','Use paid amounts for settlement workload and avoid adding distinct order counts across methods',row_number() over(),to_jsonb(x)
FROM (
  SELECT payment_type,count(*) entries_count,count(DISTINCT p.order_id) orders,sum(payment_value::numeric) collected FROM public.payments p JOIN delivered USING(order_id) GROUP BY 1 ORDER BY collected DESC,1
) x;

-- Q16 | Order value by method
-- Classify each order once with a separate mixed group
-- Compare baskets across methods while allowing for buyer selection
INSERT INTO results
SELECT 16,'Order value by method','Classify each order once with a separate mixed group','Compare baskets across methods while allowing for buyer selection',row_number() over(),to_jsonb(x)
FROM (
  WITH p AS (SELECT order_id,CASE WHEN count(DISTINCT payment_type)>1 THEN 'mixed' ELSE min(payment_type) END method FROM public.payments GROUP BY 1) SELECT method,count(*) orders,round(avg(sales+shipping),2) avg_due,round(avg(paid),2) avg_paid FROM p JOIN delivered USING(order_id) GROUP BY 1 ORDER BY avg_due DESC,1
) x;

-- Q17 | Card instalments
-- Group card entries by instalment count
-- Compare transaction sizes before testing financing offers
INSERT INTO results
SELECT 17,'Card instalments','Group card entries by instalment count','Compare transaction sizes before testing financing offers',row_number() over(),to_jsonb(x)
FROM (
  SELECT payment_installments,count(*) transactions,round(avg(payment_value::numeric),2) avg_entry FROM public.payments JOIN delivered USING(order_id) WHERE payment_type='credit_card' GROUP BY 1 ORDER BY 1
) x;

-- Q18 | Payment splits
-- Count payment entries per delivered order
-- Repeated entries can be valid splits and merit reconciliation
INSERT INTO results
SELECT 18,'Payment splits','Count payment entries per delivered order','Repeated entries can be valid splits and merit reconciliation',row_number() over(),to_jsonb(x)
FROM (
  SELECT entries,count(*) orders,round(avg(paid),2) avg_paid FROM delivered GROUP BY 1 ORDER BY 1
) x;

-- Q19 | Delivery and reviews
-- Compare poor ratings by calendar days past promise
-- Check whether longer delays coincide with more poor ratings
INSERT INTO results
SELECT 19,'Delivery and reviews','Compare poor ratings by calendar days past promise','Check whether longer delays coincide with more poor ratings',row_number() over(),to_jsonb(x)
FROM (
  SELECT CASE WHEN delay IS NULL THEN 'unknown' WHEN delay<=0 THEN 'on time' WHEN delay<=7 THEN '1-7 late' ELSE '8+ late' END band,count(*) orders,count(score) reviewed,round(avg(score),2) rating,round(100*avg((score<=2)::int),2) poor_pct FROM delivered GROUP BY 1 ORDER BY poor_pct DESC NULLS LAST,1
) x;

-- Q20 | Basket complexity and reviews
-- Compare single and multiple items within late status
-- Look for packing issues if differences persist within timing groups
INSERT INTO results
SELECT 20,'Basket complexity and reviews','Compare single and multiple items within late status','Look for packing issues if differences persist within timing groups',row_number() over(),to_jsonb(x)
FROM (
  SELECT units>1 multiple,delay>0 late,count(score) reviewed,round(100*avg((score<=2)::int),2) poor_pct FROM delivered GROUP BY 1,2 ORDER BY poor_pct DESC NULLS LAST,1,2
) x;

-- Q21 | Regional delay
-- Rank customer states by late rate among at least 100 measured deliveries
-- Prioritize states with both high rates and material late counts
INSERT INTO results
SELECT 21,'Regional delay','Rank customer states by late rate among at least 100 measured deliveries','Prioritize states with both high rates and material late counts',row_number() over(),to_jsonb(x)
FROM (
  SELECT region,count(*) measured,count(*) FILTER(WHERE delay>0) late,round(100*avg((delay>0)::int),2) late_pct,round(avg(delay) FILTER(WHERE delay>0),2) days_late FROM delivered WHERE delay IS NOT NULL GROUP BY 1 HAVING count(*)>=100 ORDER BY late_pct DESC,1
) x;

-- Q22 | Monthly logistics
-- Measure transit days and late rate by purchase month
-- Investigate service dips alongside order volume
INSERT INTO results
SELECT 22,'Monthly logistics','Measure transit days and late rate by purchase month','Investigate service dips alongside order volume',row_number() over(),to_jsonb(x)
FROM (
  SELECT mon,count(delay) measured,round(avg(transit),2) days,round(100*avg((delay>0)::int),2) late_pct FROM delivered GROUP BY 1 ORDER BY 1 DESC
) x;

-- Q23 | Lead origin
-- Divide wins by all leads per origin
-- Compare conversion alongside sample size and follow up time
INSERT INTO results
SELECT 23,'Lead origin','Divide wins by all leads per origin','Compare conversion alongside sample size and follow up time',row_number() over(),to_jsonb(x)
FROM (
  SELECT origin,count(*) leads,sum(won) wins,round(100*avg(won),2) win_pct FROM funnel GROUP BY 1 ORDER BY win_pct DESC,1
) x;

-- Q24 | Landing pages
-- Rank pages with at least 30 leads by observed conversion
-- Test strong pages while controlling for traffic source
INSERT INTO results
SELECT 24,'Landing pages','Rank pages with at least 30 leads by observed conversion','Test strong pages while controlling for traffic source',row_number() over(),to_jsonb(x)
FROM (
  SELECT landing_page_id,count(*) leads,sum(won) wins,round(100*avg(won),2) win_pct FROM funnel GROUP BY 1 HAVING count(*)>=30 ORDER BY win_pct DESC,1 LIMIT 20
) x;

-- Q25 | Lead maturity
-- Compare contact cohorts with 30 days before latest observed event
-- Compare fixed conversion windows and verify observation cutoff
INSERT INTO results
SELECT 25,'Lead maturity','Compare contact cohorts with 30 days before latest observed event','Compare fixed conversion windows and verify observation cutoff',row_number() over(),to_jsonb(x)
FROM (
  WITH x AS (SELECT greatest(max(first_contact_date),max(won_date::date)) cutoff FROM funnel) SELECT date_trunc('month',first_contact_date)::date cohort,count(*) leads,round(100*avg(CASE WHEN won_date::date-first_contact_date BETWEEN 0 AND 30 THEN 1 ELSE 0 END),2) win30_pct FROM funnel,x WHERE first_contact_date<=cutoff-30 GROUP BY 1 ORDER BY 1
) x;

-- Q26 | Deal speed
-- Average days to win by segment among wins only
-- Plan onboarding capacity without inferring conversion from winners alone
INSERT INTO results
SELECT 26,'Deal speed','Average days to win by segment among wins only','Plan onboarding capacity without inferring conversion from winners alone',row_number() over(),to_jsonb(x)
FROM (
  SELECT business_segment,count(*) wins,round(avg(won_date::date-first_contact_date),2) days FROM funnel WHERE won=1 GROUP BY 1 ORDER BY wins DESC,1
) x;

-- Q27 | Order reconciliation
-- Compare payments with sales plus shipping by status and classify missing sides
-- Audit discrepancies separately from cancellations and missing records
INSERT INTO results
SELECT 27,'Order reconciliation','Compare payments with sales plus shipping by status and classify missing sides','Audit discrepancies separately from cancellations and missing records',row_number() over(),to_jsonb(x)
FROM (
  SELECT status,CASE WHEN sales IS NULL AND paid IS NULL THEN 'both absent' WHEN sales IS NULL OR shipping IS NULL THEN 'missing charges' WHEN paid IS NULL THEN 'missing payment' WHEN abs(paid-sales-shipping)<=0.01 THEN 'within cent' ELSE 'difference' END result,count(*) orders,sum(sales) goods,sum(shipping) freight,sum(paid) payments,sum(paid-sales-shipping) net_gap,sum(abs(paid-sales-shipping)) absolute_gap FROM fact GROUP BY 1,2 ORDER BY 1,2
) x;

-- Q28 | Largest discrepancies
-- Filter delivered differences over one cent and sort by magnitude
-- Trace these order IDs to payment records before attributing losses
INSERT INTO results
SELECT 28,'Largest discrepancies','Filter delivered differences over one cent and sort by magnitude','Trace these order IDs to payment records before attributing losses',row_number() over(),to_jsonb(x)
FROM (
  SELECT order_id,sales,shipping,paid,paid-sales-shipping gap FROM delivered WHERE abs(paid-sales-shipping)>0.01 ORDER BY abs(paid-sales-shipping) DESC,1 LIMIT 20
) x;
COMMIT;
SELECT * FROM m2.results ORDER BY id,seq;
