-- SERIAL (equivalente conceptual a MAXDOP=1)
SET max_parallel_workers_per_gather = 0;

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
WITH base AS (
  SELECT
    pulocationid,
    to_timestamp(floor(extract(epoch from pickup_datetime) / 900) * 900) AS bucket_15m
  FROM cma.fhv_trips
)
SELECT pulocationid, bucket_15m, count(*)
FROM base
GROUP BY pulocationid, bucket_15m;

-- PARALELO (equivalente conceptual a MAXDOP=8)
SET max_parallel_workers_per_gather = 8;

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
WITH base AS (
  SELECT
    pulocationid,
    to_timestamp(floor(extract(epoch from pickup_datetime) / 900) * 900) AS bucket_15m
  FROM cma.fhv_trips
)
SELECT pulocationid, bucket_15m, count(*)
FROM base
GROUP BY pulocationid, bucket_15m;
