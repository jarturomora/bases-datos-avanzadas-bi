# Laboratorio 5 — PostgreSQL + MADlib + pgAdmin (Docker)

Este proyecto levanta un entorno listo para ejecutar las consultas de *Machine Learning in-DB* del laboratorio:
- **PostgreSQL 15**
- **MADlib** (extensión instalada en la imagen)
- **pgAdmin 4**
- Carga automática del dataset **retail_sales_dataset.csv** en un **esquema estrella** (dim_cliente, dim_producto, dim_tiempo, fact_ventas)

## Requisitos
- Docker Desktop (Windows 11)
- WSL2 recomendado

## Estructura
```
.
├─ docker-compose.yml
├─ data/
│  └─ retail_sales_dataset.csv
└─ initdb/
   ├─ 00_init.sql
   └─ 01_load_data.sql
```

## Arranque
En la carpeta del proyecto:

```bash
docker compose up -d
```

Servicios:
- PostgreSQL: `localhost:5432` (db: `retail_dw`, user/pass: `postgres/postgres`)
- pgAdmin: `http://localhost:8080` (user/pass: `admin@example.com` / `admin`)

## Conexión desde pgAdmin
1. Abrir pgAdmin en `http://localhost:8080`
2. Add New Server:
   - **Host name/address**: `postgres` (nombre del servicio en compose)
   - **Port**: `5432`
   - **Maintenance DB**: `retail_dw`
   - **Username**: `postgres`
   - **Password**: `postgres`

## Verificación
Ejecuta en pgAdmin:

```sql
SELECT madlib.version();

SELECT COUNT(*) FROM dim_cliente;
SELECT COUNT(*) FROM dim_producto;
SELECT COUNT(*) FROM dim_tiempo;
SELECT COUNT(*) FROM fact_ventas;
```

## Nota sobre recargas
- `01_load_data.sql` hace `TRUNCATE fact_ventas` antes de recargar, para evitar duplicados si reinicias el contenedor.
- Si quieres reset completo: `docker compose down -v` (borra volumen de datos).
