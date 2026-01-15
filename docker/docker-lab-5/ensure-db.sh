#!/usr/bin/env bash
set -e

./docker-entrypoint.sh postgres &
pid="$!"

until pg_isready -U "${POSTGRES_USER:-postgres}" >/dev/null 2>&1; do
  sleep 1
done

DB="${POSTGRES_DB:-retail_dw}"

# 1) Crear la BD si no existe
psql -U "${POSTGRES_USER:-postgres}" -d postgres -tc "SELECT 1 FROM pg_database WHERE datname='${DB}'" | grep -q 1 \
  || psql -U "${POSTGRES_USER:-postgres}" -d postgres -c "CREATE DATABASE ${DB};"

# 2) Instalar extensiones en retail_dw (no en postgres)
psql -U "${POSTGRES_USER:-postgres}" -d "${DB}" -c "CREATE EXTENSION IF NOT EXISTS plpython3u;"

# 3) Desplegar MADlib en retail_dw
MADPACK="$(command -v madpack || true)"
if [ -z "$MADPACK" ] && [ -x /usr/local/madlib/bin/madpack ]; then
  MADPACK="/usr/local/madlib/bin/madpack"
fi

if [ -z "$MADPACK" ]; then
  echo "ERROR: madpack no encontrado en el contenedor."
  echo "Comprueba la imagen o instala MADlib con una imagen que incluya madpack."
  exit 1
fi

"$MADPACK" -s madlib -p postgres -c postgres@localhost:5432/${DB} install

# 4) Crear esquema si falta (00_init.sql)
psql -U postgres -d "${DB}" -tc "SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='fact_ventas'" | grep -q 1 \
  || psql -U postgres -d "${DB}" -f /docker-entrypoint-initdb.d/00_init.sql

# 5) Cargar datos si falta staging o si fact_ventas está vacía (01_load_data.sql)
# (elige una condición: staging inexistente o fact_ventas vacía)
psql -U postgres -d "${DB}" -tc "SELECT 1 FROM information_schema.tables WHERE table_schema='public' AND table_name='staging_retail'" | grep -q 1 \
  || psql -U postgres -d "${DB}" -f /docker-entrypoint-initdb.d/01_load_data.sql

wait "$pid"
