-- Q2: Top part TYPES by 1995 delivered revenue
-- Joins LINEITEM -> PART on P_PARTKEY = L_PARTKEY.
-- Includes each type's share of total 1995 delivered revenue (window over grand total).

SELECT  P_TYPE,
        ROUND(SUM(L_EXTENDEDPRICE * (1 - L_DISCOUNT)), 2) AS revenue,
        COUNT(*) AS lineitems,
        ROUND(
          SUM(L_EXTENDEDPRICE * (1 - L_DISCOUNT))
          / SUM(SUM(L_EXTENDEDPRICE * (1 - L_DISCOUNT))) OVER (),
          4
        ) AS share_of_1995_revenue
FROM    TPCH.LINEITEM
JOIN    TPCH.PART ON P_PARTKEY = L_PARTKEY
WHERE   L_SHIPDATE BETWEEN DATE '1995-01-01' AND DATE '1995-12-31'
  AND   L_RETURNFLAG = 'N'
GROUP BY P_TYPE
ORDER BY revenue DESC
LIMIT 10;