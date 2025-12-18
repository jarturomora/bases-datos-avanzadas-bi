-- 1) Densidad por zona y franja de 15 minutos
WITH base AS (
  SELECT
    pulocationid,
    to_timestamp(floor(extract(epoch from pickup_datetime) / 900) * 900) AS bucket_15m
  FROM cma.fhv_trips
)
SELECT pulocationid, bucket_15m, count(*) AS trips
FROM base
GROUP BY pulocationid, bucket_15m
ORDER BY bucket_15m, pulocationid
LIMIT 50;

-- 2) Pre-agregación (tabla resumen)
CREATE TABLE IF NOT EXISTS cma.fhv_density_15m (
  pulocationid INT NOT NULL,
  bucket_15m   TIMESTAMP NOT NULL,
  trips        BIGINT NOT NULL,
  PRIMARY KEY (pulocationid, bucket_15m)
);

TRUNCATE cma.fhv_density_15m;

INSERT INTO cma.fhv_density_15m (pulocationid, bucket_15m, trips)
SELECT
  pulocationid,
  to_timestamp(floor(extract(epoch from pickup_datetime) / 900) * 900) AS bucket_15m,
  count(*) AS trips
FROM cma.fhv_trips
GROUP BY pulocationid, bucket_15m;

-- Consulta rápida sobre pre-agregado
SELECT *
FROM cma.fhv_density_15m
ORDER BY bucket_15m, pulocationid
LIMIT 50;

-- 3) Vista “federada” (UNION ALL sobre particiones físicas)
CREATE OR REPLACE VIEW cma.fhv_trips_federated AS
SELECT * FROM cma.fhv_trips_p1
UNION ALL
SELECT * FROM cma.fhv_trips_p2
UNION ALL
SELECT * FROM cma.fhv_trips_p3;

-- Consulta agregada consolidada
SELECT pulocationid, count(*) AS trips
FROM cma.fhv_trips_federated
GROUP BY pulocationid
ORDER BY trips DESC
LIMIT 10;
