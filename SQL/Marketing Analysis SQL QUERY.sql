-- ---------------------------------------------------------------------
-- Data Quality checks
-- Performing row counts on all the tables
SELECT 'market_context' as table_name, COUNT(*) As row_count FROM market_context
UNION ALL
SELECT 'monthly_channels' as table_name, COUNT(*) AS row_count FROM monthly_channels
UNION ALL
SELECT 'monthly_customers' as table_name, COUNT(*) AS row_count FROM monthly_customers;
-- Check for missing values in monthly_channels 
SELECT	SUM(CASE WHEN ad_spend_kes IS NULL THEN 1 ELSE 0 END) as Null_spend,
		SUM(CASE WHEN impressions IS NULL THEN 1 ELSE 0 END) as Null_impressions,
        SUM(CASE WHEN clicks IS NULL THEN 1 ELSE 0 END) as Null_clicks,
        SUM(CASE WHEN leads IS NULL THEN 1 ELSE 0 END) as Null_leads,
        SUM(CASE WHEN new_customers IS NULL THEN 1 ELSE 0 END) as Null_new_customers,
        SUM(CASE WHEN attributed_revenue_kes IS NULL THEN 1 ELSE 0 END) as Null_revenue
FROM monthly_channels; 

-- checking for duplicate month and channel pairs
SELECT month_start, channel, COUNT(*) AS duplicates
FROM monthly_channels
GROUP BY month_start,channel
HAVING duplicates > 1; 

-- Checking for funnel logic
SELECT * 
FROM monthly_channels
WHERE clicks > impressions OR leads > clicks OR new_customers > leads
   OR ad_spend_kes <= 0 OR attributed_revenue_kes <= 0;

-- checking customer roll-foward i.e opening_customers + new_customers  - churned_customers = closing_customers
SELECT month_start, opening_customers,new_customers,churned_customers,closing_customers
FROM monthly_customers
WHERE opening_customers + new_customers  - churned_customers <> closing_customers; 

-- Check Each month's opening customers should be equal to the previous month's closing customers
WITH asl AS (
	SELECT month_start, opening_customers,
		LAG(closing_customers) OVER (ORDER BY month_start) AS previous_month_closing
	FROM monthly_customers
)
SELECT month_start, opening_customers, previous_month_closing
FROM asl
WHERE previous_month_closing IS NOT NULL AND opening_customers <> previous_month_closing;

-- Checking Reconciliation i.e Channels new customers should add upto the customer table
SELECT u.month_start, u.new_customers AS Customer_table, SUM(c.new_customers) AS channel_total
FROM monthly_customers u
JOIN monthly_channels c ON c.month_start = u.month_start
GROUP BY u.month_start, u.new_customers
HAVING u.new_customers <> SUM(c.new_customers);

-- DATA ANALYSIS
-- -----------------------------------------------
-- Full year KPIs by channels, ranked by Return On Ad Spend(ROAS)
Select Channel,
		SUM(ad_spend_kes) AS spend_kes,
        SUM(new_customers) AS customers,
        ROUND(SUM(ad_spend_kes) / SUM(new_customers),0) AS cac_kes,
        ROUND(SUM(attributed_revenue_kes) / SUM(ad_spend_kes),2) AS roas,
        ROUND(SUM(new_customers) / SUM(leads) * 100,1) AS lead_to_customer_pct,
        ROUND(SUM(ad_spend_kes) / (SELECT SUM(ad_spend_kes) FROM monthly_channels) * 100,1) AS share_of_spend_pct,
        RANK() OVER (ORDER BY SUM(attributed_revenue_kes) / SUM(ad_spend_kes) DESC) AS roas_rank
FROM monthly_channels
GROUP BY channel
ORDER BY roas_rank;

-- Funnel by channel analysis : where do prospects drop out
SELECT channel,
		SUM(impressions) AS impressions,
        SUM(clicks) AS clicks,
        SUM(leads) AS leads,
        SUM(new_customers) AS customers,
        ROUND(SUM(clicks) / SUM(impressions) * 100,2) AS impression_to_click_pct,
        ROUND(SUM(leads) / SUM(clicks) *100,2) AS click_to_lead_pct,
        ROUND(SUM(new_customers) / SUM(leads) * 100,2) AS lead_to_customer_pct,
        ROUND(SUM(ad_spend_kes) / SUM(clicks),0) AS cost_per_click_kes,
        ROUND(SUM(ad_spend_kes) / SUM(leads),0) AS cost_per_lead_kes
        FROM monthly_channels
        GROUP BY channel
        ORDER BY channel;
        
-- Channel x month KPI table 
SELECT month_start, channel
		ad_spend_kes,
        new_customers,
        ROUND(ad_spend_kes / NULLIF(new_customers,0),0) AS cac_kes,
        ROUND(attributed_revenue_kes / NULLIF(ad_spend_kes,0),2) AS roas,
        ROUND(new_customers / NULLIF(leads,0) * 100, 1) AS lead_to_customer_pct
FROM monthly_channels
ORDER BY month_start, channel

-- TRENDS AND SEASONALITY (How Does Performance move over Time?)

-- Blended Monthly Performance with month on month change

WITH monthly AS (
	SELECT month_start,
			SUM(ad_spend_kes) AS spend_kes,
            SUM(new_customers) AS new_customers,
            SUM(attributed_revenue_kes) AS revenue_kes
	FROM monthly_channels
    GROUP BY month_start
)
SELECT month_start, spend_kes,new_customers,
	ROUND(spend_kes / new_customers, 0) AS blended_cac_kes,
	ROUND(revenue_kes / spend_kes, 2) AS blended_roas,
    ROUND((new_customers - LAG(new_customers) OVER (ORDER BY month_start))
			/ LAG (new_customers) OVER (ORDER BY month_start) * 100,1) AS new_customer_pct,
	ROUND((spend_kes / new_customers - LAG( spend_kes / new_customers) OVER (ORDER BY month_start))
			/ LAG( spend_kes / new_customers) OVER (ORDER BY month_start) * 100,1) AS cac_mom_pct
FROM monthly
GROUP BY month_start;

-- Seasonality index: Each month's new customers versus the 12-month average (100 = average)
WITH monthly AS (
	SELECT month_start, SUM(new_customers) as new_customers, SUM(ad_spend_kes) AS spend_kes
    FROM monthly_channels
    GROUP BY month_start
)
SELECT month_start, new_customers, spend_kes,
		ROUND(new_customers / AVG(new_customers) OVER() *100,0) AS customer_index,
        ROUND(spend_kes / AVG(spend_kes) OVER() * 100,0) AS spend_index
FROM monthly 
GROUP BY  month_start;

-- Best and Worst Month for each channel (by CAC)
WITH ranked AS (
	SELECT channel, month_start, ad_spend_kes / NULLIF(new_customers, 0) AS cac,
    RANK() OVER (PARTITION BY channel ORDER BY ad_spend_kes / NULLIF(new_customers, 0) ASC) AS best_rank,
    RANK() OVER (PARTITION BY channel ORDER BY ad_spend_kes / NULLIF(new_customers,0) DESC) AS worst_rank
    FROM monthly_channels
)
SELECT channel, month_start, ROUND(cac, 0) AS cac_kes,
		CASE WHEN best_rank = 1 THEN 'best_month' ELSE 'worst_month' END AS label
FROM ranked
WHERE best_rank = 1 OR worst_rank = 1
ORDER BY channel, label;

-- RETENTION AND CHURN 
-- monthly churn with a 3-month moving average and net growth
SELECT month_start, opening_customers, new_customers, churned_customers, closing_customers,
		ROUND(churned_customers / opening_customers * 100, 2) AS churn_pct,
        ROUND(AVG(churned_customers / opening_customers * 100)
			OVER (ORDER BY month_start ROWS BETWEEN 2 PRECEDING AND CURRENT ROW), 2) AS churn_3m_avg_pct,
        ROUND((closing_customers - opening_customers) / opening_customers * 100,2) AS net_growth_pct
FROM monthly_customers
ORDER BY month_start;

-- Year summary: customers won vs lost
SELECT MIN(opening_customers) AS start_customers,
		SUM(new_customers) AS total_acquired,
        SUM(churned_customers) AS total_churned,
        MAX(closing_customers) AS end_customers,
        ROUND(SUM(churned_customers) / SUM(new_customers) * 100,1) AS churned_customer_pct_of_acquired
        FROM monthly_customers;

-- STEP 6: MARKET CONTEXT (do outside conditions explain performance?)
-- Pearson correlation on 12 monthly points: a first look only, not proof of cause. 
WITH monthly AS (
	SELECT u.month_start,
		   u.new_customers,
           ROUND(SUM(c.ad_spend_kes) / u.new_customers, 2) AS blended_cac,
           m.insurance_quote_search_index AS quote_search_index,
           m.benchmark_cpc_kes,
           m.inflation_rate,
           m.central_bank_rate
	FROM monthly_customers u
    JOIN monthly_channels c ON c.month_start = u.month_start
    JOIN market_context m ON m.month_start = u.month_start
    GROUP BY u.month_start, u.new_customers, m.insurance_quote_search_index, 
			m.benchmark_cpc_kes, m.inflation_rate, m.central_bank_rate
)
SELECT 'new_customers' AS target, 'quote_search_index' AS variable,
		ROUND((AVG(new_customers * quote_search_index) - AVG(new_customers) * AVG(quote_search_index)) /
        (SQRT(AVG(new_customers * new_customers) - AVG(new_customers) * AVG(new_customers)) * SQRT(AVG(quote_search_index * quote_search_index) - AVG(quote_search_index) * AVG(quote_search_index))),2) AS correlation
        FROM monthly
        UNION ALL
 SELECT 'new_customers' AS target, 'benchmark_cpc_kes' AS market_variable,
       ROUND((AVG(new_customers * benchmark_cpc_kes) - AVG(new_customers) * AVG(benchmark_cpc_kes)) /
             (SQRT(AVG(new_customers * new_customers) - AVG(new_customers) * AVG(new_customers)) * SQRT(AVG(benchmark_cpc_kes * benchmark_cpc_kes) - AVG(benchmark_cpc_kes) * AVG(benchmark_cpc_kes))), 2) AS correlation
FROM monthly
UNION ALL
SELECT 'new_customers' AS target, 'inflation_rate' AS market_variable,
       ROUND((AVG(new_customers * inflation_rate) - AVG(new_customers) * AVG(inflation_rate)) /
             (SQRT(AVG(new_customers * new_customers) - AVG(new_customers) * AVG(new_customers)) * SQRT(AVG(inflation_rate * inflation_rate) - AVG(inflation_rate) * AVG(inflation_rate))), 2) AS correlation
FROM monthly
UNION ALL
SELECT 'new_customers' AS target, 'central_bank_rate' AS market_variable,
       ROUND((AVG(new_customers * central_bank_rate) - AVG(new_customers) * AVG(central_bank_rate)) /
             (SQRT(AVG(new_customers * new_customers) - AVG(new_customers) * AVG(new_customers)) * SQRT(AVG(central_bank_rate * central_bank_rate) - AVG(central_bank_rate) * AVG(central_bank_rate))), 2) AS correlation
FROM monthly
UNION ALL
SELECT 'blended_cac' AS target, 'quote_search_index' AS market_variable,
       ROUND((AVG(blended_cac * quote_search_index) - AVG(blended_cac) * AVG(quote_search_index)) /
             (SQRT(AVG(blended_cac * blended_cac) - AVG(blended_cac) * AVG(blended_cac)) * SQRT(AVG(quote_search_index * quote_search_index) - AVG(quote_search_index) * AVG(quote_search_index))), 2) AS correlation
FROM monthly
UNION ALL
SELECT 'blended_cac' AS target, 'benchmark_cpc_kes' AS market_variable,
       ROUND((AVG(blended_cac * benchmark_cpc_kes) - AVG(blended_cac) * AVG(benchmark_cpc_kes)) /
             (SQRT(AVG(blended_cac * blended_cac) - AVG(blended_cac) * AVG(blended_cac)) * SQRT(AVG(benchmark_cpc_kes * benchmark_cpc_kes) - AVG(benchmark_cpc_kes) * AVG(benchmark_cpc_kes))), 2) AS correlation
FROM monthly
UNION ALL
SELECT 'blended_cac' AS target, 'inflation_rate' AS market_variable,
       ROUND((AVG(blended_cac * inflation_rate) - AVG(blended_cac) * AVG(inflation_rate)) /
             (SQRT(AVG(blended_cac * blended_cac) - AVG(blended_cac) * AVG(blended_cac)) * SQRT(AVG(inflation_rate * inflation_rate) - AVG(inflation_rate) * AVG(inflation_rate))), 2) AS correlation
FROM monthly
UNION ALL
SELECT 'blended_cac' AS target, 'central_bank_rate' AS market_variable,
       ROUND((AVG(blended_cac * central_bank_rate) - AVG(blended_cac) * AVG(central_bank_rate)) /
             (SQRT(AVG(blended_cac * blended_cac) - AVG(blended_cac) * AVG(blended_cac)) * SQRT(AVG(central_bank_rate * central_bank_rate) - AVG(central_bank_rate) * AVG(central_bank_rate))), 2) AS correlation
FROM monthly;
       
 -- STEP 7: BUDGET WHAT-IF (move budget from the weakest to the strongest channel)
-- Assumes CAC stays constant, which is optimistic: real channels saturate.
WITH ch AS (
	SELECT channel,
			SUM(ad_spend_kes) AS spend_kes,
            SUM(new_customers) AS new_customers,
            SUM(attributed_revenue_kes) AS revenue
	FROM monthly_channels
	GROUP BY channel
    ),
ranked AS (
	SELECT channel, spend_kes, new_customers,  revenue,
		spend_kes / new_customers AS cac,
		RANK () OVER (ORDER BY revenue / spend_kes DESC) AS best_rank,
        RANK () OVER (ORDER BY revenue / spend_kes ASC) AS worst_rank
	FROM ch
),
params AS (
	SELECT 1000000 AS shift_kes
)
SELECT w.channel AS move_from,
	   b.channel AS move_to,
       p.shift_kes,
       ROUND(p.shift_kes / w.cac, 0) AS customer_lost,
       ROUND(p.shift_kes / b.cac, 0) AS customer_gained,
       ROUND(p.shift_kes / b.cac - p.shift_kes / w.cac, 0) AS net_customers
FROM ranked w
JOIN ranked b ON b.best_rank = 1
CROSS JOIN params p 
WHERE w.worst_rank = 1;

CREATE OR REPLACE VIEW vw_channel_kpis AS
SELECT month_start, channel,
       ad_spend_kes, impressions, clicks, leads, new_customers, attributed_revenue_kes,
       ROUND(clicks / NULLIF(impressions, 0), 4) AS ctr,
       ROUND(new_customers / NULLIF(leads, 0), 4) AS lead_to_customer_rate,
       ROUND(ad_spend_kes / NULLIF(new_customers, 0), 0) AS cac_kes,
       ROUND(attributed_revenue_kes / NULLIF(ad_spend_kes, 0), 2) AS roas
FROM monthly_channels;

CREATE OR REPLACE VIEW vw_monthly_summary AS
SELECT u.month_start, u.new_customers, u.churned_customers, u.closing_customers,
		ROUND(u.churned_customers / opening_customers, 4) AS churn_rate,
        SUM(ad_spend_kes) AS total_ad_spend_kes,
        ROUND(SUM(c.ad_spend_kes) / u.new_customers, 0) AS blended_cac_kes,
        ROUND(SUM(c.attributed_revenue_kes) / SUM(c.ad_spend_kes), 2) AS blended_roas,
        m.central_bank_rate, m.inflation_rate, m.kes_per_usd,
        m.vehicle_registrations_index, m.insurance_quote_search_index,m.benchmark_cpc_kes
        FROM monthly_customers u
JOIN monthly_channels c ON c.month_start = u.month_start
JOIN market_context m ON m.month_start = u.month_start
GROUP BY u.month_start, u.opening_customers, u.new_customers, u.churned_customers, u.closing_customers,
         m.central_bank_rate, m.inflation_rate, m.kes_per_usd,
         m.vehicle_registrations_index, m.insurance_quote_search_index, m.benchmark_cpc_kes;

SELECT * FROM vw_channel_kpis ORDER BY month_start, channel;
SELECT * FROM vw_monthly_summary ORDER BY month_start;

        
        
    
    




