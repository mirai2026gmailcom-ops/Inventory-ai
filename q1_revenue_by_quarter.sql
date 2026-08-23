-- Q1: Delivered revenue by quarter (1995 only; bundled sample has L_RETURNFLAG='N' rows only from 1995+)
-- Metric: L_EXTENDEDPRICE * (1 - L_DISCOUNT), per TPC-H convention.
-- Filter: L_RETURNFLAG = 'N' means the lineitem was delivered and not returned.

SELECT  YEAR(L_SHIPDATE)                                  AS yr,
        CAST(FLOOR((MONTH(L_SHIPDATE) - 1) / 3) + 1 AS INT) AS qtr,
        ROUND(SUM(L_EXTENDEDPRICE * (1 - L_DISCOUNT)), 2) AS revenue,
        COUNT(*) AS lineitems
FROM    TPCH.LINEITEM
WHERE   L_SHIPDATE BETWEEN DATE '1995-01-01' AND DATE '1995-12-31'
  AND   L_RETURNFLAG = 'N'
GROUP BY YEAR(L_SHIPDATE), FLOOR((MONTH(L_SHIPDATE) - 1) / 3)
ORDER BY yr, qtr;