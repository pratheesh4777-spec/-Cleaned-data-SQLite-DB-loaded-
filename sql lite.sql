SELECT 
    f.amfi_code,
    f.scheme_name,
    f.fund_house,
    a.total_aum,
    a.date_key AS reporting_date
FROM fact_aum a
JOIN dim_fund f ON a.amfi_code = f.amfi_code
WHERE a.date_key = (SELECT MAX(date_key) FROM fact_aum)
ORDER BY a.total_aum DESC
LIMIT 5;
SELECT 
    f.asset_class,
    d.calendar_year,
    d.month_name,
    ROUND(AVG(n.nav), 4) AS avg_monthly_nav
FROM fact_nav n
JOIN dim_fund f ON n.amfi_code = f.amfi_code
JOIN dim_date d ON n.date_key = d.date_key
GROUP BY f.asset_class, d.calendar_year, d.calendar_month, d.month_name
ORDER BY f.asset_class, d.calendar_year, d.calendar_month;
WITH annual_sip AS (
    SELECT 
        d.calendar_year,
        SUM(t.amount) AS total_sip_amount
    FROM fact_transactions t
    JOIN dim_date d ON t.date_key = d.date_key
    WHERE t.transaction_type = 'SIP'
    GROUP BY d.calendar_year
)
SELECT 
    curr.calendar_year AS current_year,
    curr.total_sip_amount AS current_year_inflow,
    prev.total_sip_amount AS previous_year_inflow,
    ROUND(((curr.total_sip_amount - prev.total_sip_amount) / prev.total_sip_amount) * 100, 2) AS yoy_growth_percentage
FROM annual_sip curr
LEFT JOIN annual_sip prev ON curr.calendar_year = prev.calendar_year + 1
ORDER BY curr.calendar_year;
-- If state is stored inside your demographic files, adapt the JOIN structure
SELECT 
    -- Assuming a master lookup or attribute; if absent, we query count volume 
    t.kyc_status, 
    COUNT(t.transaction_id) AS total_transactions,
    ROUND(SUM(t.amount), 2) AS total_investment_volume
FROM fact_transactions t
GROUP BY t.kyc_status
ORDER BY total_investment_volume DESC;
SELECT 
    f.amfi_code,
    f.scheme_name,
    f.asset_class,
    p.expense_ratio,
    p.date_key AS evaluation_date
FROM fact_performance p
JOIN dim_fund f ON p.amfi_code = f.amfi_code
WHERE p.expense_ratio < 1.0 
  AND p.date_key = (SELECT MAX(date_key) FROM fact_performance)
ORDER BY p.expense_ratio ASC;
SELECT 
    f.scheme_name,
    f.fund_house,
    p.date_key AS anomaly_date,
    p.return_1y,
    p.return_3y,
    p.expense_ratio
FROM fact_performance p
JOIN dim_fund f ON p.amfi_code = f.amfi_code
WHERE p.is_anomaly = 1
ORDER BY p.date_key DESC;
SELECT 
    f.asset_class,
    SUM(CASE WHEN t.transaction_type IN ('SIP', 'Lumpsum') THEN t.amount ELSE 0 END) AS gross_inflow,
    SUM(CASE WHEN t.transaction_type = 'Redemption' THEN t.amount ELSE 0 END) AS gross_outflow,
    SUM(CASE WHEN t.transaction_type IN ('SIP', 'Lumpsum') THEN t.amount ELSE -t.amount END) AS net_retained_cash
FROM fact_transactions t
JOIN dim_fund f ON t.amfi_code = f.amfi_code
GROUP BY f.asset_class
ORDER BY net_retained_cash DESC;
WITH investor_balances AS (
    SELECT 
        t.investor_id,
        t.amfi_code,
        SUM(CASE WHEN t.transaction_type = 'Redemption' THEN -t.units ELSE t.units END) AS current_units
    FROM fact_transactions t
    GROUP BY t.investor_id, t.amfi_code
),
latest_nav AS (
    SELECT amfi_code, nav
    FROM fact_nav
    WHERE date_key = (SELECT MAX(date_key) FROM fact_nav)
)
SELECT 
    b.investor_id,
    ROUND(SUM(b.current_units * n.nav), 2) AS total_portfolio_value_inr
FROM investor_balances b
JOIN latest_nav n ON b.amfi_code = n.amfi_code
WHERE b.current_units > 0
GROUP BY b.investor_id
ORDER BY total_portfolio_value_inr DESC
LIMIT 10;
SELECT 
    d.is_weekend,
    d.is_market_holiday,
    COUNT(t.transaction_id) AS order_count,
    ROUND(AVG(t.amount), 2) AS average_ticket_size
FROM fact_transactions t
JOIN dim_date d ON t.date_key = d.date_key
GROUP BY d.is_weekend, d.is_market_holiday;
SELECT 
    f.scheme_name,
    f.asset_class,
    p.expense_ratio,
    p.return_3y
FROM fact_performance p
JOIN dim_fund f ON p.amfi_code = f.amfi_code
WHERE p.expense_ratio > 1.5 
  AND p.return_3y < (SELECT AVG(return_3y) FROM fact_performance WHERE asset_class = f.asset_class)
  AND p.date_key = (SELECT MAX(date_key) FROM fact_performance)
ORDER BY p.return_3y ASC;