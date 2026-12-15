CREATE SCHEMA IF NOT EXISTS m2;
CREATE TABLE IF NOT EXISTS m2.leads(mql_id text PRIMARY KEY, first_contact_date date, landing_page_id text, origin text);
CREATE TABLE IF NOT EXISTS m2.deals(mql_id text PRIMARY KEY REFERENCES m2.leads,seller_id text,sdr_id text,sr_id text,won_date timestamp,business_segment text,lead_type text,lead_behaviour_profile text,has_company text,has_gtin text,average_stock text,business_type text,declared_product_catalog_size numeric,declared_monthly_revenue numeric);
SELECT table_schema,table_name,string_agg(column_name,', ' ORDER BY ordinal_position) AS columns
FROM information_schema.columns WHERE table_schema IN ('public','m2') GROUP BY 1,2 ORDER BY 1,2;
