BEGIN;
SET LOCAL search_path=m2,public;
DO $$ BEGIN
IF NOT EXISTS(SELECT FROM leads) OR NOT EXISTS(SELECT FROM deals) THEN RAISE EXCEPTION 'Import both funnel CSVs first'; END IF;
IF EXISTS(SELECT FROM public.orders GROUP BY order_id HAVING count(*)>1)
OR EXISTS(SELECT FROM public.customers GROUP BY customer_id HAVING count(*)>1)
OR EXISTS(SELECT FROM public.order_items GROUP BY order_id,order_item_id HAVING count(*)>1)
OR EXISTS(SELECT FROM public.payments GROUP BY order_id,payment_sequential HAVING count(*)>1)
THEN RAISE EXCEPTION 'Duplicate key in source'; END IF;
END $$;
CREATE OR REPLACE VIEW lines AS
SELECT i.order_id,i.seller_id,i.price::numeric amount,i.freight_value::numeric freight,
coalesce(t.product_category_name_english,p.product_category_name,'Unclassified') category
FROM public.order_items i LEFT JOIN public.products p USING(product_id)
LEFT JOIN public.category_translation t USING(product_category_name);
CREATE OR REPLACE VIEW fact AS
WITH items AS (SELECT order_id,sum(amount) sales,sum(freight) shipping,count(*) units FROM lines GROUP BY 1),
pay AS (SELECT order_id,sum(payment_value::numeric) paid,count(*) entries FROM public.payments GROUP BY 1),
rev AS (SELECT order_id,avg(review_score::numeric) score FROM public.reviews GROUP BY 1)
SELECT o.order_id,c.customer_unique_id buyer,c.customer_state region,o.order_status status,
o.order_purchase_timestamp::timestamp purchased,date_trunc('month',o.order_purchase_timestamp::timestamp)::date mon,
o.order_delivered_customer_date::date-o.order_estimated_delivery_date::date delay,
o.order_delivered_customer_date::date-o.order_purchase_timestamp::date transit,
sales,shipping,units,paid,entries,score
FROM public.orders o LEFT JOIN public.customers c USING(customer_id)
LEFT JOIN items USING(order_id) LEFT JOIN pay USING(order_id) LEFT JOIN rev USING(order_id);
DO $$ BEGIN
IF (SELECT count(*) FROM lines)<>(SELECT count(*) FROM public.order_items)
OR (SELECT count(*) FROM fact)<>(SELECT count(*) FROM public.orders)
OR EXISTS(SELECT FROM fact WHERE buyer IS NULL OR purchased IS NULL OR (status='delivered' AND sales IS NULL))
THEN RAISE EXCEPTION 'Check joins, dates, customers and delivered items'; END IF;
END $$;
CREATE TABLE IF NOT EXISTS delivered AS SELECT * FROM fact WITH NO DATA;
TRUNCATE m2.delivered;
INSERT INTO delivered SELECT * FROM fact WHERE status='delivered';
CREATE UNIQUE INDEX IF NOT EXISTS delivered_order ON delivered(order_id);
ANALYZE delivered;
CREATE OR REPLACE VIEW months AS
WITH totals AS (SELECT mon,sum(sales) revenue,count(*) n FROM delivered GROUP BY 1)
SELECT d::date period,coalesce(revenue,0) revenue,coalesce(n,0) n
FROM generate_series((SELECT min(mon) FROM totals)::timestamp,(SELECT max(mon) FROM totals)::timestamp,interval '1 month') d
LEFT JOIN totals ON mon=d;
CREATE OR REPLACE VIEW activity AS
SELECT DISTINCT buyer,mon,min(mon) OVER(PARTITION BY buyer) cohort FROM delivered;
CREATE OR REPLACE VIEW funnel AS
SELECT l.*,d.won_date,d.seller_id,d.business_segment,d.lead_type,
(d.won_date IS NOT NULL)::int won FROM leads l LEFT JOIN deals d USING(mql_id);
COMMIT;
SELECT (SELECT count(*) FROM m2.fact) orders,count(*) delivered,count(DISTINCT buyer) buyers,
sum(sales) merchandise,(SELECT count(*) FROM m2.leads) leads,(SELECT sum(won) FROM m2.funnel) wins FROM m2.delivered;
