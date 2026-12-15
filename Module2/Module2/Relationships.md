# Database relationships and measurement rules

Use the cleaned Olist e-commerce data from Module 1 and the two marketing CSVs. Base source https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce

## Public schema and load order

1. customers (customer_id PK, customer_unique_id, customer_state), sellers (seller_id PK), category_translation (product_category_name PK, product_category_name_english), products (product_id PK, product_category_name), geolocation (many observations per ZIP prefix). Product category can be absent or untranslated. Use a left join with fallback. ZIP prefixes repeat, so use customer_state directly for state analysis.
2. orders (order_id PK, customer_id FK → customers, order_status, order_purchase_timestamp, order_delivered_customer_date, order_estimated_delivery_date). Use customer_unique_id to follow a person across orders.
3. order_items (order_id + order_item_id PK, product_id, seller_id, price, freight_value) links many lines to one order, product and seller via their IDs. Seller metrics use seller_id on the line. One order can involve multiple sellers.
4. payments (order_id + payment_sequential PK, payment_type, payment_value, payment_installments) and reviews (review_id, order_id, review_score) each have a many-to-one relationship to orders. Check review_id plus order_id as the candidate key. Earlier profiling found repeated review IDs. Verify the actual constraint and counts before relying on the imported reviews.
5. m2.leads has one row per mql_id. m2.deals allows zero or one deal per lead via its primary and foreign key. Seller ID is a logical link to sellers. Funnel and store coverage may differ. Do not discard wins lacking a store match. A win uses a recorded won_date and is a proxy for onboarding.

## Analytical model

- lines preserves one item. fact aggregates items, payments and reviews separately to one row per order before joining. Two items and two payments joined directly would create four rows. Monetary values use BRL. Sales means delivered merchandise at purchase date, excluding freight. Reconciliation includes freight and all statuses. A positive gap means paid exceeds recorded charges. Missing records remain unknown. Cancellations alone cannot establish returns.
- delivered is a refreshable reporting table with a unique order index. months fills missing calendar months with zero observed sales. Verify gaps are genuine before interpreting growth. First and last periods can be incomplete. Growth with zero prior sales is undefined.
- activity is one buyer per active month. Cohort is first observed delivered purchase month. Age k retention is distinct active buyers at k divided by original cohort size. A buyer may skip months and return. Last observed month is conservatively excluded. Month zero should be 100%. Repeat purchase includes separate orders in the same month.
- Late means actual delivery date after the promised date. Same calendar day is on time. Poor means mean order rating at most 2. Null scores are excluded from rating rates. Seller service attributes shared order outcomes to each participating seller once. These comparisons are observational.
- funnel retains unsuccessful leads. Segment and lead_type are only available for closed deals. Use origin and landing page for conversion. Q25 uses the latest event as an approximate cutoff. Check whether data collection ended earlier for one source.
- Minimum volumes of 20 orders, 100 buyers or deliveries and 30 leads are exploratory choices. Test sensitivity. Q08 ranks by revenue only. Q09 measures service separately. Q24 and Q09 limit display to 20. results stores one JSON object per output row plus query metadata. Its sequence is for display. Use the explicit ranking fields for ties.
