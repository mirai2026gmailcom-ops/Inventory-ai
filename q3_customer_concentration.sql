-- Q3: Customer concentration / Pareto in 1995 delivered revenue
-- CUMULATIVE: for each threshold (top 1%, top 5%, top 10%, top 20%, top 50%),
-- what share of total revenue does the TOP N customers (ranked by revenue) represent?

WITH cust_rev AS (
  SELECT  C_CUSTKEY,
          SUM(L_EXTENDEDPRICE * (1 - L_DISCOUNT)) AS revenue
  FROM    TPCH.LINEITEM
  JOIN    TPCH.ORDERS   ON O_ORDERKEY = L_ORDERKEY
  JOIN    TPCH.CUSTOMER ON C_CUSTKEY  = O_CUSTKEY
  WHERE   L_SHIPDATE BETWEEN DATE '1995-01-01' AND DATE '1995-12-31'
    AND   L_RETURNFLAG = 'N'
  GROUP BY C_CUSTKEY
),
ranked AS (
  SELECT  C_CUSTKEY,
          revenue,
          ROW_NUMBER() OVER (ORDER BY revenue DESC) AS rk,
          COUNT(*)    OVER ()                       AS total_customers,
          SUM(revenue) OVER ()                      AS total_revenue
  FROM    cust_rev
),
buckets(bucket_label, top_n) AS (
  VALUES ('top_01_pct',  CAST(CEIL(0.01 * (SELECT COUNT(*) FROM cust_rev)) AS INT)),
         ('top_05_pct',  CAST(CEIL(0.05 * (SELECT COUNT(*) FROM cust_rev)) AS INT)),
         ('top_10_pct',  CAST(CEIL(0.10 * (SELECT COUNT(*) FROM cust_rev)) AS INT)),
         ('top_20_pct',  CAST(CEIL(0.20 * (SELECT COUNT(*) FROM cust_rev)) AS INT)),
         ('top_50_pct',  CAST(CEIL(0.50 * (SELECT COUNT(*) FROM cust_rev)) AS INT))
)
SELECT  b.bucket_label,
        b.top_n                                  AS customers_in_slice,
        r.total_customers,
        ROUND(100.0 * b.top_n / r.total_customers, 2) AS pct_of_customers,
        ROUND(SUM(r.revenue), 2)                 AS cumulative_revenue,
        ROUND(100.0 * SUM(r.revenue) / MAX(r.total_revenue), 2) AS pct_of_revenue
FROM    buckets b
JOIN    ranked  r ON r.rk <= b.top_n
GROUP BY b.bucket_label, b.top_n, r.total_customers
ORDER BY b.top_n;