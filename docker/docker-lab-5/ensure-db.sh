#!/usr/bin/env bash
set -e

# Arranca postgres en background
./docker-entrypoint.sh postgres &
pid="$!"

# Espera a que postgres responda
until pg_isready -U "${POSTGRES_USER:-postgres}" >/dev/null 2>&1; do
  sleep 1
done

# Crea la BD si no existe
DB="${POSTGRES_DB:-retail_dw}"
psql -U "${POSTGRES_USER:-postgres}" -d postgres -tc "SELECT 1 FROM pg_database WHERE datname='${DB}'" | grep -q 1 \
  || psql -U "${POSTGRES_USER:-postgres}" -d postgres -c "CREATE DATABASE ${DB};"

# Si la BD se crea en un volumen “viejo”, necesitas ejecutar init SQL manualmente una vez:
# (opcional) Ejecutar scripts si las tablas no existen
psql -U "${POSTGRES_USER:-postgres}" -d "${DB}" -tc "SELECT 1 FROM information_schema.tables WHERE table_name='fact_ventas'" | grep -q 1 \
  || psql -U "${POSTGRES_USER:-postgres}" -d "${DB}" -f /docker-entrypoint-initdb.d/00_init.sql

psql -U "${POSTGRES_USER:-postgres}" -d "${DB}" -tc "SELECT 1 FROM information_schema.tables WHERE table_name='staging_retail'" | grep -q 1 \
  || psql -U "${POSTGRES_USER:-postgres}" -d "${DB}" -f /docker-entrypoint-initdb.d/01_load_data.sql

# Trae postgres al foreground
wait "$pid"
