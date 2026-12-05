/*	=============================================================================================
	1.0 - SCHEMA CREATION & STANDARDIZATION OF MIXED-FREQUENCY SERIES
	Title: Empirical Testing of Short-Run Business Cycle Models in the Philippines (2021-2026)
	Objective: Enforce Star-Schema integrity (dim_period, dim_indicators, fact_macro_series) via
		foreign keys and unique constraints, and standardizes mixed-frequency series to quarterly
		granularity using indicator-specific roll-up rules.
	=============================================================================================
	FILE OUTLINE:
		1.1 DIMENSION: TIME PERIODS (Handling both Monthly YYYYMM and Quarterly YYYYQn)
		1.2 DIMENSION: MACROECONOMIC INDICATORS & METADATA
		1.3 UNCONSTRAINED STAGING TABLE: Catching text/formatting issues cleanly before promotion
		1.4 FACT TABLE: Standardized Macroeconomic Observations
		1.5 SANITY CHECKS: UNMATCHED PERIOD_ID (1), INDICATOR_CODE (2) AND NUMERIC REGEX (3)
		1.6 PROMOTING ROWS INTO fact_macro_series
		1.7 CONFIRMING LOAD AND CLEARING stg_macro_raw
		1.8 FINAL VERIFICATION: MASTER SUMMARY
		1.9 QUARTERLY ROLL-UP VIEW (vw_macro_quarterly)
		1.10 SANITY CHECK ON QUARTERLY ROLL-UP VIEW
		1.11 MACRO CYCLES VIEW (vw_macro_cycles)
		1.12 SANITY CHECKS ON MACRO CYCLES VIEW

	=============================================================================================
	WORKFLOW NOTES: CSV IMPORT, STAGING VALIDATION & FACT PROMOTION
	
	A. Staging Table (stg_macro_raw):
		Acts as an unconstrained intake buffer (TEXT columns, no FK constraints) so raw CSVs
		(e.g. stg_macro_series_GDPexp.csv, CPI, LFS, Monetary/External/Rates series) can be
		imported with UTF-8 encoding and headers without failing mid-load on formatting quirks.
		
	B. Import & Truncate Cadence:
		Truncate stg_macro_raw before loading a new CSV if running file-by-file, or load all
		staging CSVs sequentially before running a single batch validation and promotion pass.
		
	C. Pre-Promotion Sanity Checks (Section 1.5):
		1) Unmatched period_id: Verifies every non-blank period_id matches dim_period.period_id.
		2) Unmatched indicator_code: Verifies every indicator_code exists in dim_indicators.
		3) Numeric regex check on raw_value: Catches non-numeric strings before ::NUMERIC casting.

		Promote only when ALL three checks return 0 anomalous rows.
		
	D. Promotion & Idempotency (Section 1.6):
		Promotes validated rows into fact_macro_series (keyed by period_id, indicator_id) using 
		ON CONFLICT DO UPDATE so re-runs safely refresh obs_value, revision_flag, and loaded_at
		without creating duplicate observations.
		
	E. Known Partial-Quarter Behavior (Sections 1.9 - 1.12): 
		Incomplete recent quarters (such as partial 2026Q4 with n_months_in_q < 3) may have
		NULL EOP_TO_Q values or fewer than 3 monthly observations; filter to complete quarters
		or valid lags when running cycle/volatility comparisons. 
		
	*/
--	=============================================================================================
-- 1.1 DIMENSION: TIME PERIODS (Handling both Monthly YYYYMM and Quarterly YYYYQn)
--	=============================================================================================

	CREATE TABLE dim_period(
		period_id INTEGER PRIMARY KEY,
		period_code VARCHAR(10) NOT NULL UNIQUE,
		grain VARCHAR(2) NOT NULL CHECK(grain IN ('Q', 'M')),
		year_num SMALLINT NOT NULL,
		quarter_num SMALLINT NOT NULL CHECK (quarter_num BETWEEN 1 AND 4),
		month_num SMALLINT NULL CHECK(month_num BETWEEN 1 AND 12),
		month_name VARCHAR(15) NULL,
		period_start DATE NOT NULL,
		period_end DATE NOT NULL,
		is_quarter_end BOOLEAN NOT NULL,
		is_analysis_win BOOLEAN NOT NULL
	);

--	=============================================================================================
-- 1.2 DIMENSION: MACROECONOMIC INDICATORS & METADATA
--	=============================================================================================

	CREATE TABLE dim_indicators(
		indicator_id VARCHAR(5) PRIMARY KEY,
		indicator_code VARCHAR(30) NOT NULL UNIQUE,
		indicator_name VARCHAR(150) NOT NULL,
		domain_group VARCHAR(20) NOT NULL,
		source_agency VARCHAR(5) NOT NULL CHECK (source_agency IN ('PSA', 'BSP', 'BTr')),
		source_file VARCHAR(40) NOT NULL,
		native_grain VARCHAR(2) NOT NULL CHECK (native_grain IN ('Q', 'M')),
		unit_code VARCHAR(20) NOT NULL,
		aggregation_rule VARCHAR(15) NOT NULL CHECK (aggregation_rule IN ('NATIVE_Q', 'AVG_TO_Q', 'EOP_TO_Q', 'SUM_TO_Q')),
		model_tag VARCHAR(10) NOT NULL
	);
	
	SELECT * FROM dim_indicators;

--	=============================================================================================
-- 1.3 UNCONSTRAINED STAGING TABLE: Catching text/formatting issues cleanly before promotion
--	=============================================================================================

	CREATE TABLE stg_macro_raw (
	period_id TEXT,
	indicator_code TEXT,
	raw_value TEXT,
	revision_flag TEXT
	);

--	=============================================================================================
-- 1.4 FACT TABLE: Standardized Macroeconomic Observations
--	=============================================================================================

	CREATE TABLE fact_macro_series (
		period_id INTEGER NOT NULL REFERENCES dim_period(period_id),
		indicator_id VARCHAR(10) NOT NULL REFERENCES dim_indicators(indicator_id),
		obs_value NUMERIC(18,4) NOT NULL,
		revision_flag VARCHAR(5) NULL,
		loaded_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
		PRIMARY KEY (period_id, indicator_id)
	);

--	=============================================================================================
-- 1.5 SANITY CHECKS: UNMATCHED PERIOD_ID (1), INDICATOR_CODE (2) AND NUMERIC REGEX (3)
--	=============================================================================================

	SELECT DISTINCT TRIM(s.period_id) AS unmatched_period_id
	FROM stg_macro_raw s
	LEFT JOIN dim_period p ON TRIM(s.period_id)::INTEGER = p.period_id
	WHERE p.period_id IS NULL;
	
	SELECT DISTINCT TRIM(s.indicator_code) AS unmatched_indicator_code
	FROM stg_macro_raw s
	LEFT JOIN dim_indicators i ON TRIM(s.indicator_code) = i.indicator_code
	WHERE i.indicator_code IS NULL;
	
	SELECT period_id, indicator_code, raw_value
	FROM stg_macro_raw
	WHERE NULLIF(TRIM(raw_value), '') IS NOT NULL
	AND REPLACE(TRIM(raw_value), ',', '') !~ '^-?\d+(\.\d+)?$';

--	=============================================================================================
-- 1.6 PROMOTING ROWS INTO fact_macro_series
--	=============================================================================================

	INSERT INTO fact_macro_series (period_id, indicator_id, obs_value, revision_flag)
	SELECT
		TRIM(s.period_id)::INTEGER AS period_id,
		i.indicator_id,
		REPLACE(TRIM(s.raw_value), ',', '')::NUMERIC(18,4) AS obs_value,
		NULLIF(UPPER(TRIM(s.revision_flag)), '') AS revision_flag
	FROM stg_macro_raw s
	JOIN dim_indicators i
		ON UPPER(TRIM(s.indicator_code)) = i.indicator_code
	WHERE NULLIF(TRIM(s.raw_value), '') IS NOT NULL
	ON CONFLICT (period_id, indicator_id) DO UPDATE
	SET obs_value = EXCLUDED.obs_value,
		revision_flag = EXCLUDED.revision_flag,
		loaded_at = NOW();

--	=============================================================================================
-- 1.7 CONFIRMING LOAD AND CLEARING stg_macro_raw
--	=============================================================================================

	SELECT 
		i.indicator_id,
		i.indicator_code,
		COUNT(*) AS row_count,
		MIN(p.period_code) AS start_period,
		MAX(p.period_code) AS end_period
	FROM fact_macro_series f
	JOIN dim_indicators i USING (indicator_id)
	JOIN dim_period p USING (period_id)
	GROUP BY 1, 2
	ORDER BY 1;
	
	TRUNCATE TABLE stg_macro_raw;

--	=============================================================================================
-- 1.8 FINAL VERIFICATION: MASTER SUMMARY
--	=============================================================================================

	SELECT
		i.source_agency,
		i.domain_group,
		f.indicator_id,
		i.indicator_code,
		i.native_grain,
		i.aggregation_rule,
		COUNT(*) AS n_obs,
		MIN(p.period_code) AS min_period,
		MAX(p.period_code) AS max_period
	FROM fact_macro_series f
	JOIN dim_indicators i USING (indicator_id)
	JOIN dim_period p USING (period_id)
	GROUP BY 1,2,3,4,5,6
	ORDER BY 1, 3;

--	=============================================================================================
-- 1.9 QUARTERLY ROLL-UP VIEW (vw_macro_quarterly) w/ sanity check on null values
--	=============================================================================================

	CREATE OR REPLACE VIEW vw_macro_quarterly AS
	WITH quarterly_targets AS (
	    SELECT
	        period_id AS q_period_id,
	        period_code AS q_period_code,
	        year_num,
	        quarter_num,
	        period_start,
	        period_end,
	        is_analysis_win
	    FROM dim_period
	    WHERE grain = 'Q'
	),
	mapped_obs AS (
	    SELECT
	        qt.q_period_id,
	        qt.q_period_code,
	        qt.year_num,
	        qt.quarter_num,
	        qt.period_end AS q_period_end,
	        qt.is_analysis_win,
	        i.indicator_id,
	        i.indicator_code,
	        i.indicator_name,
	        i.domain_group,
	        i.source_agency,
	        i.unit_code,
	        i.aggregation_rule,
	        i.model_tag,
	        p.grain AS obs_grain,
	        p.month_num AS obs_month_num,
	        p.period_end AS obs_period_end,
	        p.is_quarter_end,
	        f.obs_value
	    FROM fact_macro_series f
	    JOIN dim_indicators i
	        ON f.indicator_id = i.indicator_id
	    JOIN dim_period p
	        ON f.period_id = p.period_id
	    JOIN quarterly_targets qt
	        ON p.year_num = qt.year_num
	       AND p.quarter_num = qt.quarter_num
	)
	SELECT
	    q_period_id,
	    q_period_code,
	    year_num,
	    quarter_num,
	    is_analysis_win,
	    indicator_id,
	    indicator_code,
	    indicator_name,
	    domain_group,
	    source_agency,
	    unit_code,
	    aggregation_rule,
	    model_tag,
	    CASE aggregation_rule
	        WHEN 'NATIVE_Q' THEN MAX(CASE WHEN obs_grain = 'Q' THEN obs_value END)
	        WHEN 'AVG_TO_Q' THEN AVG(CASE WHEN obs_grain = 'M' THEN obs_value END)
	        WHEN 'SUM_TO_Q' THEN SUM(CASE WHEN obs_grain = 'M' THEN obs_value END)
	        WHEN 'EOP_TO_Q' THEN MAX(CASE WHEN obs_grain = 'M' AND obs_period_end = q_period_end THEN obs_value END)
	    END::NUMERIC(18, 4) AS q_value,
	    COUNT(CASE WHEN obs_grain = 'M' THEN obs_value END) AS n_months_in_q
	FROM mapped_obs
	GROUP BY
	    q_period_id,
	    q_period_code,
	    year_num,
	    quarter_num,
	    is_analysis_win,
	    indicator_id,
	    indicator_code,
	    indicator_name,
	    domain_group,
	    source_agency,
	    unit_code,
	    aggregation_rule,
	    model_tag;

--	=============================================================================================
-- 1.10 SANITY CHECK ON QUARTERLY ROLL-UP VIEW
--	=============================================================================================

	SELECT
		q_period_code,
		indicator_code,
		aggregation_rule,
		n_months_in_q,
		q_value
	FROM vw_macro_quarterly
	WHERE q_value IS NULL
	ORDER BY q_period_code, indicator_code;

--	=============================================================================================
-- 1.11 MACRO CYCLES VIEW (vw_macro_cycles)
--	=============================================================================================

	CREATE OR REPLACE VIEW vw_macro_cycles AS
	WITH base_q AS (
	    SELECT
	        q_period_id,
	        q_period_code,
	        year_num,
	        quarter_num,
	        is_analysis_win,
	        indicator_id,
	        indicator_code,
	        indicator_name,
	        domain_group,
	        source_agency,
	        unit_code,
	        aggregation_rule,
	        model_tag,
	        q_value,
	        n_months_in_q
	    FROM vw_macro_quarterly
	    WHERE q_value IS NOT NULL
	      AND (
	          aggregation_rule IN ('NATIVE_Q', 'EOP_TO_Q')
	          OR (aggregation_rule IN ('AVG_TO_Q', 'SUM_TO_Q') AND n_months_in_q = 3)
	      )
	),
	with_lags AS (
	    SELECT
	        *,
	        LAG(q_value, 1) OVER (PARTITION BY indicator_id ORDER BY q_period_id) AS prev_1q_val,
	        LAG(q_value, 4) OVER (PARTITION BY indicator_id ORDER BY q_period_id) AS prev_4q_val,
	        AVG(q_value) OVER (
	            PARTITION BY indicator_id
	            ORDER BY q_period_id
	            ROWS BETWEEN 3 PRECEDING AND CURRENT ROW
	        ) AS sql_ma4_trend
	    FROM base_q
	),
	with_qoq AS (
	    SELECT
	        *,
	        CASE
	            WHEN unit_code IN ('PCT_PA', 'PCT') AND prev_1q_val IS NOT NULL
	                THEN q_value - prev_1q_val
	            WHEN prev_1q_val IS NOT NULL AND prev_1q_val <> 0
	                THEN ((q_value - prev_1q_val) / ABS(prev_1q_val)) * 100.0
	        END AS qoq_change_raw
	    FROM with_lags
	),
	with_vol AS (
	    SELECT
	        *,
	        STDDEV(qoq_change_raw) OVER (
	            PARTITION BY indicator_id
	            ORDER BY q_period_id
	            ROWS BETWEEN 7 PRECEDING AND CURRENT ROW
	        ) AS roll_8q_vol
	    FROM with_qoq
	)
	SELECT
	    q_period_id,
	    q_period_code,
	    year_num,
	    quarter_num,
	    is_analysis_win,
	    indicator_id,
	    indicator_code,
	    indicator_name,
	    domain_group,
	    source_agency,
	    unit_code,
	    aggregation_rule,
	    model_tag,
	    q_value,
	    n_months_in_q,
	    prev_1q_val,
	    prev_4q_val,
	    CASE
	        WHEN unit_code IN ('PCT_PA', 'PCT') THEN NULL
	        WHEN prev_1q_val IS NOT NULL AND prev_1q_val <> 0
	            THEN (((q_value - prev_1q_val) / ABS(prev_1q_val)) * 100.0)::NUMERIC(12, 4)
	    END AS qoq_pct,
	    CASE
	        WHEN unit_code IN ('PCT_PA', 'PCT') THEN NULL
	        WHEN prev_4q_val IS NOT NULL AND prev_4q_val <> 0
	            THEN (((q_value - prev_4q_val) / ABS(prev_4q_val)) * 100.0)::NUMERIC(12, 4)
	    END AS yoy_pct,
	    CASE
	        WHEN unit_code IN ('PCT_PA', 'PCT') AND prev_1q_val IS NOT NULL
	            THEN (q_value - prev_1q_val)::NUMERIC(12, 4)
	    END AS qoq_pp_diff,
	    CASE
	        WHEN unit_code IN ('PCT_PA', 'PCT') AND prev_4q_val IS NOT NULL
	            THEN (q_value - prev_4q_val)::NUMERIC(12, 4)
	    END AS yoy_pp_diff,
	    sql_ma4_trend::NUMERIC(18, 4) AS sql_ma4_trend,
	    CASE
	        WHEN unit_code IN ('PCT_PA', 'PCT')
	            THEN (q_value - sql_ma4_trend)::NUMERIC(12, 4)
	        WHEN q_value > 0 AND sql_ma4_trend > 0
	            THEN (((q_value - sql_ma4_trend) / sql_ma4_trend) * 100.0)::NUMERIC(12, 4)
	    END AS sql_ma4_cycle,
	    roll_8q_vol::NUMERIC(12, 4) AS roll_8q_vol
	FROM with_vol;

--	=============================================================================================
-- 1.12: SANITY CHECKS ON MACRO CYCLES VIEW (vw_macro_cycles)
--	=============================================================================================

	SELECT
	    unit_code,
	    COUNT(*) AS total_rows,
	    COUNT(qoq_pct) AS non_null_qoq_pct,
	    COUNT(yoy_pct) AS non_null_yoy_pct,
	    COUNT(qoq_pp_diff) AS non_null_qoq_pp,
	    COUNT(yoy_pp_diff) AS non_null_yoy_pp,
	    COUNT(sql_ma4_trend) AS non_null_ma4_trend,
	    COUNT(sql_ma4_cycle) AS non_null_ma4_cycle,
	    COUNT(roll_8q_vol) AS non_null_roll_8q_vol
	FROM vw_macro_cycles
	GROUP BY unit_code
	ORDER BY unit_code;
	
	WITH numbered AS (
	    SELECT
	        *,
	        ROW_NUMBER() OVER (PARTITION BY indicator_id ORDER BY q_period_id) AS q_seq
	    FROM vw_macro_cycles
	)
	SELECT
	    q_period_code,
	    indicator_code,
	    unit_code,
	    q_seq,
	    q_value,
	    qoq_pct,
	    yoy_pct,
	    qoq_pp_diff,
	    yoy_pp_diff,
	    sql_ma4_cycle
	FROM numbered
	WHERE (
	    unit_code NOT IN ('PCT', 'PCT_PA')
	    AND ((q_seq > 1 AND qoq_pct IS NULL) OR (q_seq > 4 AND yoy_pct IS NULL))
	)
	OR (
	    unit_code IN ('PCT', 'PCT_PA')
	    AND ((q_seq > 1 AND qoq_pp_diff IS NULL) OR (q_seq > 4 AND yoy_pp_diff IS NULL))
	)
	OR (q_seq >= 4 AND sql_ma4_trend IS NULL)
	ORDER BY indicator_code, q_period_id;
		