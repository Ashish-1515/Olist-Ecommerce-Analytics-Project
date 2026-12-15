# Olist | Module 2 working guide
Advanced SQL and analytical data modelling • PostgreSQL • Vulance

This is a study and execution kit. Run on your own Module 1 database, verify the outputs, adapt the SQL and write your conclusions independently. No real results or execution plans are bundled.

## 1  Prepare on Windows

1. Right-click the downloaded ZIP → Extract All. Create a separate folder called Evidence inside Module2. Keep source CSVs outside this folder.
2. Open pgAdmin 4 → Servers → your PostgreSQL server → Databases. Choose the database containing your nine cleaned tables. Right-click it → Query Tool. Confirm the database name at the top. Do not delete or recreate your database.
3. Use the folder icon (Open File) in Query Tool to open 01_sources.sql. Press F5 with no text selected. Read Data Output. It creates two empty marketing tables in a dedicated schema. Use a fresh schema name throughout the scripts if m2 already holds unrelated work.
4. Check public contains orders, customers, order_items, products, sellers, payments, reviews, category_translation and geolocation. Compare column names against Relationships.md. If a name differs, edit the corresponding reference in the scripts. If all tables are absent, check the selected database. The scripts depend on Module 1 and do not rebuild it.
5. Download the marketing funnel ZIP from https://www.kaggle.com/datasets/olistbr/marketing-funnel-olist and extract it. Open each CSV in a text editor and match its header order to 01. Use raw CSVs, without saving through Excel. Check the portal supplementary files and documentation for corrections, extra keys or definitions. They were unavailable for this kit.
6. Right-click Schemas → Refresh. Expand m2 → Tables. Right-click leads → Import/Export Data → Import. Browse to olist_marketing_qualified_leads_dataset.csv. Set format CSV, encoding UTF8, Header Yes, delimiter comma, quote and escape double quote. Leave all columns selected in file order. Click OK. Wait for success. Repeat on deals with olist_closed_deals_dataset.csv. Leads must load first. Do not import again after success. A duplicate key needs investigation. Compare IDs and source rows before changing constraints.
7. Run the following separately in Query Tool and compare to CSV record counts excluding headers.

    SELECT (SELECT count(*) FROM m2.leads) leads,
           (SELECT count(*) FROM m2.deals) deals,
           (SELECT count(*) FROM m2.deals WHERE won_date IS NULL) missing_win_dates;

If missing dates exist, investigate before interpreting conversion. If a file has different headers, correct the staging table mapping before import. Never invent missing marketing values.

## 2  Build and verify

Open each numbered file in the same database and press F5 once. If a transaction fails, execute ROLLBACK in that tab, read the first error in Messages and fix it before rerunning the file.

- 02_model.sql creates views and refreshes only the m2.delivered snapshot. Compare the result with Module 1. Earlier counts were 99,441 orders and 96,478 delivered. Investigate differences before continuing. Save the grid as checks.csv.
- 03_analysis.sql refreshes m2.results. It contains 28 numbered INSERT … SELECT statements. Each stores one investigation. The last SELECT displays all rows. Click Download as CSV / Save results in Data Output (not the editor save button). Save as Evidence/outputs.csv with headers. JSON in the output field holds the named columns of each answer. In Excel use Data → From Text/CSV with UTF-8.
- For a normal grid of one query, execute SET search_path=m2,public; in a separate Query Tool tab. Open 03 in that tab. Select only the SQL inside FROM ( and ) x; for that question, including WITH if present. Press F5. Do not rerun an isolated INSERT because it appends duplicate output. Rerun the full file to reset results.
- 04_report.sql → save as Evidence/query_summary.csv. This gives the first result per question, purpose, logic and a suggested decision. Inspect the full output for comparisons. Empty questions need an explanation. Check thresholds before deciding to change them.
- 05_before.sql removes only the kit's test index and refreshes statistics. Run twice and save the second grid as Evidence/before.csv. 06_after.sql builds the date index. Run twice and save the second grid as Evidence/after.csv. Use the same date in both files. If March 1, 2018 has no purchases, choose a populated day. For more reliable timing repeat each SELECT with EXPLAIN three times per condition and record the median. Compare the scan node, actual rows at the scan, shared hits/reads and Execution Time. Record existing indexes and cache effects. Both queries must return identical counts and sums when run without EXPLAIN. A sequential scan may still win. Never claim improvement from cost estimates alone.
- If the source changes, rerun 02 through 06. Keep scripts and output from the same run together.

## 3  Independent accuracy checks

Run these in a fresh Query Tool. The first two differences should be zero. The third query should return no rows. Investigate any exception. Confirm a few order IDs from Q28 by summing their original item and payment rows separately.

    SELECT (SELECT sum(price::numeric) FROM public.order_items JOIN public.orders USING(order_id) WHERE order_status='delivered') - (SELECT sum(sales) FROM m2.delivered) AS goods_difference;
    SELECT (SELECT sum(payment_value::numeric) FROM public.payments JOIN public.orders USING(order_id) WHERE order_status='delivered') - (SELECT sum(paid) FROM m2.delivered) AS payment_difference;
    SELECT * FROM m2.results WHERE id=13 AND (output->>'age_months')::int=0 AND (output->>'retained_pct')::numeric<>100;

## 4  Finish and submit

1. Open Findings.md in a text editor or copy it into Word. Replace every prompt with measured figures and your reasoning. Add one evidence-based interpretation per query using query_summary.csv and outputs.csv. Include both successful and unfavorable results. Save as Findings.pdf or completed Markdown. Remove unused prompts.
2. Include the six SQL files, Relationships.md, finished findings and Evidence folder. Include Module 1 schema SQL or reference its exact location. To export existing DDL in pgAdmin, right-click database → Backup → Plain format → select public schema only → Only schema enabled, no data, exclude privileges and owner. Inspect the SQL before sharing. Include the cleaned file loading order from Relationships.md. Remove credentials, large dumps and private data.
3. In your Olist GitHub repository use Add file → Upload files. Drag the Module2 folder and commit with a descriptive message. Check the folder in the repository. Copy its URL. Confirm the reviewer can access it. No live demo is required.
4. On Windows right-click the finished folder → Compress to ZIP file. Check Properties → Size below 25 MB. Open the ZIP to verify its contents. In Vulance select Module 2, paste the GitHub URL, upload the completed ZIP, enter your own remarks and click Update Module 2 Submission. Reopen and confirm the submitted link and filename. Portal deadline shown is 18 December 2026 at 05:30 AM. Verify portal timezone and aim for 17 December.
5. Suggested remarks after verification — “The Module2 folder contains 28 SQL investigations, relationship notes, exported results, a findings report and before/after execution plans. Run files 01–06 in order with the marketing import after 01. Key finding [insert your verified result and query number].”
