-- Q4 (revised): Cross-dataset correlation between ENERGY and WEATHER for Q1 2025.
--
-- HONEST FRAMING: the bundled TPCH sample ends in 1998, while ENERGY and WEATHER
-- are 2023-2025. There is NO temporal overlap between TPCH and the other two datasets,
-- so a TPCH-vs-anything correlation would return NULL (verified by inspection).
--
-- What we CAN do honestly: correlate ENERGY (Q1 2025) with WEATHER (Q1 2025) at the
-- daily grain. Both datasets span 2025-01-01 to 2025-03-31, giving ~90 paired days.
--
-- Question: does daily mean temperature (or precipitation) correlate with daily total
-- energy consumption (kWh) across all meters and cities?
--
-- Pearson r via the standard sum-product formula. n is the number of paired days.

WITH e_daily AS (
  SELECT  CAST(READING_TS AS DATE) AS d,
          SUM(KWH) AS total_kwh
  FROM    ENERGY.ENERGY_READINGS
  GROUP BY CAST(READING_TS AS DATE)
),
w_daily AS (
  SELECT  W_DATE AS d,
          AVG(TEMP_AVG_C)   AS avg_temp_c,
          SUM(PRECIP_MM)    AS total_precip_mm
  FROM    WEATHER.WEATHER_DAILY
  GROUP BY W_DATE
),
joined AS (
  SELECT  e.d,
          e.total_kwh,
          w.avg_temp_c,
          w.total_precip_mm
  FROM    e_daily e
  JOIN    w_daily w ON w.d = e.d
),
agg AS (
  SELECT  COUNT(*)                                  AS n,
          SUM(total_kwh)                            AS sx_kwh,
          SUM(avg_temp_c)                           AS sx_temp,
          SUM(total_precip_mm)                      AS sx_precip,
          SUM(total_kwh * avg_temp_c)               AS sxy_kt,
          SUM(total_kwh * total_precip_mm)          AS sxy_kp,
          SUM(total_kwh * total_kwh)                AS sxx_kwh,
          SUM(avg_temp_c * avg_temp_c)              AS sxx_temp,
          SUM(total_precip_mm * total_precip_mm)    AS sxx_precip
  FROM    joined
)
SELECT
  ROUND(
    ( n*sxy_kt - sx_kwh*sx_temp )
    / NULLIFZERO(SQRT( (n*sxx_kwh - sx_kwh*sx_kwh) * (n*sxx_temp - sx_temp*sx_temp) ))
  , 4) AS corr_kwh_vs_temp_c,
  ROUND(
    ( n*sxy_kp - sx_kwh*sx_precip )
    / NULLIFZERO(SQRT( (n*sxx_kwh - sx_kwh*sx_kwh) * (n*sxx_precip - sx_precip*sx_precip) ))
  , 4) AS corr_kwh_vs_precip_mm,
  (SELECT MIN(d) FROM joined) AS first_day,
  (SELECT MAX(d) FROM joined) AS last_day,
  n AS paired_days
FROM agg;