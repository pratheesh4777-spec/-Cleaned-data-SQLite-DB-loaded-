-- Disable foreign key constraints during generation to prevent ordering issues
PRAGMA foreign_keys = OFF;

-- ============================================================================
-- DIMENSION TABLES
-- ============================================================================

-- 1. Fund Dimension
CREATE TABLE dim_fund (
    amfi_code INTEGER PRIMARY KEY,      -- In SQLite, INTEGER PRIMARY KEY auto-increments by default if text/null is passed
    scheme_name TEXT NOT NULL,
    asset_class TEXT NOT NULL CHECK(asset_class IN ('Equity', 'Debt', 'Hybrid', 'Liquid')), -- Added constraint for consistency
    sub_category TEXT,                  
    fund_house TEXT NOT NULL,           
    launch_date TEXT,                   
    status TEXT DEFAULT 'Active' CHECK(status IN ('Active', 'Suspended', 'Merged')) -- Added safety check
);

-- 2. Date Dimension
CREATE TABLE dim_date (
    date_key TEXT PRIMARY KEY,          -- ISO8601 string (YYYY-MM-DD)
    calendar_year INTEGER NOT NULL,
    calendar_quarter INTEGER NOT NULL CHECK(calendar_quarter BETWEEN 1 AND 4), -- Added range constraint
    calendar_month INTEGER NOT NULL CHECK(calendar_month BETWEEN 1 AND 12),    -- Added range constraint
    month_name TEXT NOT NULL,           
    day_of_month INTEGER NOT NULL CHECK(day_of_month BETWEEN 1 AND 31),        -- Added range constraint
    day_of_week INTEGER NOT NULL CHECK(day_of_week BETWEEN 0 AND 6),          -- Added range constraint
    is_weekend INTEGER NOT NULL CHECK(is_weekend IN (0, 1)),                  -- Enforced strict boolean integer
    is_market_holiday INTEGER DEFAULT 0 CHECK(is_market_holiday IN (0, 1))    -- Enforced strict boolean integer
);

-- ============================================================================
-- FACT TABLES
-- ============================================================================

-- 3. NAV Periodic Snapshot Fact
CREATE TABLE fact_nav (
    nav_id INTEGER PRIMARY KEY,         -- Removed AUTOINCREMENT for optimal cascade performance
    amfi_code INTEGER NOT NULL,
    date_key TEXT NOT NULL,
    nav REAL NOT NULL CHECK(nav > 0),
    FOREIGN KEY (amfi_code) REFERENCES dim_fund(amfi_code) ON DELETE CASCADE,
    FOREIGN KEY (date_key) REFERENCES dim_date(date_key)
);

-- 4. Investor Transactions Fact
CREATE TABLE fact_transactions (
    transaction_id TEXT PRIMARY KEY,    
    investor_id TEXT NOT NULL,
    amfi_code INTEGER NOT NULL,
    date_key TEXT NOT NULL,
    transaction_type TEXT NOT NULL CHECK(transaction_type IN ('SIP', 'Lumpsum', 'Redemption')),
    amount REAL NOT NULL CHECK(amount > 0),
    units REAL NOT NULL,
    kyc_status TEXT NOT NULL CHECK(kyc_status IN ('Verified', 'Registered', 'Pending', 'Failed', 'Invalid')), -- Added check constraint
    FOREIGN KEY (amfi_code) REFERENCES dim_fund(amfi_code) ON DELETE CASCADE, -- Added CASCADE to prevent orphaned transactions
    FOREIGN KEY (date_key) REFERENCES dim_date(date_key)
);

-- 5. Scheme Performance Snapshot Fact
CREATE TABLE fact_performance (
    performance_id INTEGER PRIMARY KEY, -- Removed AUTOINCREMENT
    amfi_code INTEGER NOT NULL,
    date_key TEXT NOT NULL,             
    return_1y REAL,                     
    return_3y REAL,
    return_5y REAL,
    expense_ratio REAL CHECK(expense_ratio BETWEEN 0.1 AND 2.5),
    is_anomaly INTEGER DEFAULT 0 CHECK(is_anomaly IN (0, 1)),
    FOREIGN KEY (amfi_code) REFERENCES dim_fund(amfi_code) ON DELETE CASCADE,
    FOREIGN KEY (date_key) REFERENCES dim_date(date_key)
);

-- 6. Assets Under Management (AUM) Snapshot Fact
CREATE TABLE fact_aum (
    aum_id INTEGER PRIMARY KEY,         -- Removed AUTOINCREMENT
    amfi_code INTEGER NOT NULL,
    date_key TEXT NOT NULL,             
    total_aum REAL NOT NULL CHECK(total_aum >= 0),
    live_sip_count INTEGER DEFAULT 0 CHECK(live_sip_count >= 0), -- Enforced non-negative count
    FOREIGN KEY (amfi_code) REFERENCES dim_fund(amfi_code) ON DELETE CASCADE,
    FOREIGN KEY (date_key) REFERENCES dim_date(date_key)
);

-- ============================================================================
-- PERFORMANCE OPTIMISATION INDEXES
-- ============================================================================

-- Create composite covering indexes to speed up typical time-series aggregations
CREATE INDEX idx_nav_lookup ON fact_nav(amfi_code, date_key);
CREATE INDEX idx_tx_investor ON fact_transactions(investor_id, date_key);
CREATE INDEX idx_tx_fund ON fact_transactions(amfi_code, date_key);
CREATE INDEX idx_perf_lookup ON fact_performance(amfi_code, date_key);
CREATE INDEX idx_aum_lookup ON fact_aum(amfi_code, date_key);

-- Re-enable foreign key enforcement
PRAGMA foreign_keys = ON;