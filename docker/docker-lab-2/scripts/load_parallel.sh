#!/usr/bin/env bash
set -euo pipefail

# =========================================
# Laboratorio CMA - Loader (WSL-friendly)
# =========================================

# 1) Resolver rutas absolutas (independiente del directorio de ejecución)
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DATA_DIR="${PROJECT_ROOT}/data"
SQL_DIR="${PROJECT_ROOT}/sql"

PARQUET_FILE="${DATA_DIR}/fhv_synth.parquet"
CSV_FILE="${DATA_DIR}/fhv_all.csv"

echo "PROJECT_ROOT: ${PROJECT_ROOT}"
echo "DATA_DIR:     ${DATA_DIR}"

echo "1) Levantando contenedores..."
cd "${PROJECT_ROOT}"
docker compose up -d

echo "2) Generando Parquet sintético..."
docker compose run --rm parquetgen

echo "3) Verificando Parquet en host (WSL)..."
if [ ! -f "${PARQUET_FILE}" ]; then
  echo "ERROR: No existe ${PARQUET_FILE}"
  echo "Revisa que el servicio parquetgen se ejecutó correctamente."
  exit 1
fi
ls -lh "${PARQUET_FILE}"

echo "4) Corrigiendo permisos de tablespaces (necesario en Docker)..."
docker exec -u root pg_cma bash -c "
  chown -R postgres:postgres /tablespaces
  chmod -R 700 /tablespaces
"

echo "5) Inicializando base de datos (00_init.sql idempotente)..."
docker exec -i pg_cma psql -U postgres -d cma -v ON_ERROR_STOP=1 < "${SQL_DIR}/00_init.sql"

echo "6) Convirtiendo Parquet -> CSV (DuckDB)..."
# Fijamos la imagen y llamamos explícitamente al binario duckdb
docker run --rm -v "${DATA_DIR}:/data" duckdb/duckdb:1.1.3 duckdb -c "
  COPY (
    SELECT
      hvfhs_license_num,
      dispatching_base_num,
      pickup_datetime,
      dropoff_datetime,
      PULocationID AS pulocationid,
      DOLocationID AS dolocationid,
      trip_miles,
      trip_time_sec,
      fare_amount
    FROM read_parquet('/data/fhv_synth.parquet')
  ) TO '/data/fhv_all.csv' (HEADER, DELIMITER ',');
"

if [ ! -f "${CSV_FILE}" ]; then
  echo "ERROR: No se generó ${CSV_FILE}"
  exit 1
fi
ls -lh "${CSV_FILE}"

echo "7) Cargando CSV en PostgreSQL (COPY a tabla particionada)..."
docker exec -i pg_cma psql -U postgres -d cma -v ON_ERROR_STOP=1 -c "
  COPY cma.fhv_trips (
    hvfhs_license_num,
    dispatching_base_num,
    pickup_datetime,
    dropoff_datetime,
    pulocationid,
    dolocationid,
    trip_miles,
    trip_time_sec,
    fare_amount
  )
  FROM '/data/fhv_all.csv'
  WITH (FORMAT csv, HEADER true);
"

echo "8) Validación: conteo total y por partición..."
docker exec -i pg_cma psql -U postgres -d cma -v ON_ERROR_STOP=1 -c "
  SELECT COUNT(*) AS total_filas FROM cma.fhv_trips;

  SELECT tableoid::regclass AS particion, COUNT(*) AS filas
  FROM cma.fhv_trips
  GROUP BY 1
  ORDER BY 1;
"

echo "LISTO: ya puedes abrir pgAdmin y ejecutar 02_queries.sql y 03_benchmark.sql"
echo "pgAdmin: http://localhost:8080  (admin@example.com / admin)"
