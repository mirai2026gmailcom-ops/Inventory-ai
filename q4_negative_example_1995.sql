-- Q4: Cross-dataset correlation in 1995
-- Monthly delivered revenue (TPCH.LINEITEM) vs monthly avg temperature (WEATHER.WEATHER_DAILY)
-- and monthly total energy consumption (ENERGY.ENERGY_READINGS).
-- Honest framing: TPCH, WEATHER and ENERGY describe different entities; there is no
-- shared foreign key, so we correlate by MONTH only (a temporal join) -- not by row.
-- Pearson r is computed in a single SQL via the formula
--   r = ( n*sum(xy) - sum(x)*sum(y) ) / sqrt( (n*sum(x^2) - sum(x)^2) * (n*sum(y^2) - sum(y)^2) )
-- A |r| close to 1 = strong linear relationship; close to 0 = none.

WITH tpch_monthly AS (
  SELECT  YEAR(L_SHIPDATE)  AS yr,
          MONTH(L_SHIPDATE) AS m,
          SUM(L_EXTENDEDPRICE * (1 - L_DISCOUNT)) AS revenue
  FROM    TPCH.LINEITEM
  WHERE   L_SHIPDATE BETWEEN DATE '1995-01-01' AND DATE '1995-12-31'
    AND   L_RETURNFLAG = 'N'
  GROUP BY YEAR(L_SHIPDATE), MONTH(L_SHIPDATE)
),
weather_monthly AS (
  SELECT  YEAR(W_DATE)  AS yr,
          MONTH(W_DATE) AS m,
          AVG(TEMP_AVG_C) AS avg_temp_c,
          SUM(PRECIP_MM)  AS total_precip_mm
  FROM    WEATHER.WEATHER_DAILY
  WHERE   W_DATE BETWEEN DATE '1995-01-01' AND DATE '1995-12-31'
  GROUP BY YEAR(W_DATE), MONTH(W_DATE)
),
energy_monthly AS (
  SELECT  YEAR(READING_TS)  AS yr,
          MONTH(READING_TS) AS m,
          SUM(KWH)           AS total_kwh
  FROM    ENERGY.ENERGY_READINGS
  WHERE   READING_TS BETWEEN TIMESTAMP '1995-01-01 00:00:00' AND TIMESTAMP '1995-12-31 23:59:59'
  GROUP BY YEAR(READING_TS), MONTH(READING_TS)
),
joined AS (
  SELECT  t.yr,
          t.m,
          t.revenue,
          w.avg_temp_c,
          w.total_precip_mm,
          e.total_kwh
  FROM    tpch_monthly   t
  LEFT JOIN weather_monthly w ON w.yr = t.yr AND w.m = t.m
  LEFT JOIN energy_monthly  e ON e.yr = t.yr AND e.m = t.m
),
agg AS (
  SELECT  COUNT(*) AS n,
          SUM(revenue)         AS sx_revenue,
          SUM(avg_temp_c)      AS sx_temp,
          SUM(total_precip_mm) AS sx_precip,
          SUM(total_kwh)       AS sx_kwh,
          SUM(revenue*avg_temp_c)         AS sxy_rt,
          SUM(revenue*total_precip_mm)    AS sxy_rp,
          SUM(revenue*total_kwh)          AS sxy_rk,
          SUM(revenue*revenue)            AS sxx_revenue,
          SUM(avg_temp_c*avg_temp_c)      AS sxx_temp,
          SUM(total_precip_mm*total_precip_mm) AS sxx_precip,
          SUM(total_kwh*total_kwh)        AS sxx_kwh
  FROM    joined
)
SELECT
  ROUND(
    ( n*sxy_rt - sx_revenue*sx_temp )
    / SQRT( (n*sxx_revenue - sx_revenue*sx_revenue) * (n*sxx_temp - sx_temp*sx_temp) )
  , 4) AS corr_revenue_vs_temp_c,
  ROUND(
    ( n*sxy_rp - sx_revenue*sx_precip )
    / SQRT( (n*sxx_revenue - sx_revenue*sx_revenue) * (n*sxx_precip - sx_precip*sx_precip) )
  , 4) AS corr_revenue_vs_precip_mm,
  ROUND(
    ( n*sxy_rk - sx_revenue*sx_kwh )
    / SQRT( (n*sxx_revenue - sx_revenue*sx_revenue) * (n*sxx_kwh - sx_kwh*sx_kwh) )
  , 4) AS corr_revenue_vs_total_kwh,
  n AS months_used
FROM agg;