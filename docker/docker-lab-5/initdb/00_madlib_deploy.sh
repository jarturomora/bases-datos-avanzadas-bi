#!/usr/bin/env bash
set -e

# Espera a que postgres esté listo
until pg_isready -U postgres -d retail_dw >/dev/null 2>&1; do
  sleep 1
done

# Requisito: PL/Python
psql -U postgres -d retail_dw -c "CREATE EXTENSION IF NOT EXISTS plpython3u;"

# Despliegue MADlib en la base retail_dw
/usr/local/madlib/bin/madpack -s madlib -p postgres -c postgres@localhost:5432/retail_dw install
