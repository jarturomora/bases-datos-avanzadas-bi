# Laboratorio 5 – PostgreSQL + MADlib + pgAdmin (Docker)

Este laboratorio permite ejecutar una **demo completa** de minería de datos “in-database” sobre un almacén de datos sobre retail en PostgreSQL, a través de las siguientes acciones:

1. Segmentación de clientes (K-Means)  
2. Market Basket Analysis (FP-Growth)  
3. Predicción de recompra (Regresión logística)  

Se incluye un contenedor Docker que carga automática los datos desde `data/retail_sales_dataset.csv`, así como scripts SQL reproducibles.

## 1. Arranque del entorno

Requisitos:

* Docker y Docker Compose.

El contenedor Docker puedes iniciarse desde Visual Studio Code (VSCode) con la extensión "Container Tools", o desde un terminal con el siguiente comando:

```bash
docker compose up -d
```

Servicios incluídos en el contendor:

* PostgreSQL + MADlib: `localhost:5432` (db: `retail_dw`, user/pass: `postgres/postgres`)
* pgAdmin: `http://localhost:8080` (user/pass: `admin@exmaple.com` / `admin`)

## 2. Qué se carga automáticamente

En el primer arranque (volumen vacío), PostgreSQL ejecuta los scripts de `initdb/` en orden:

* `00_schema.sql`: crea el esquema estrella + `staging_retail` + extensiones.
* `01_load_staging.sql`: hace `COPY` del CSV a `staging_retail`.
* `02_transform_star.sql`: rellena dimensiones y hechos.
* `03_sintetizar_recompras.sql`: genera compras extra (didáctico) para que K-Means / reglas / recompra sean no triviales.
* `10_kmeans.sql`, `20_fp_growth.sql`, `30_logregr.sql`: ejecutan los 3 bloques de machine learning.

Si quieres repetir la carga desde cero, puedes ejecutar los siguiente comandos desde un terminal para borrar los volúmenes de datos y los contenedores:

```bash
docker compose down -v
docker compose up -d
```

## 3. Guía didáctica para la demo (en pgAdmin / Query Tool)

### 3.1 Verificación rápida del almacén

```sql
SELECT COUNT(*) FROM dim_cliente;
SELECT COUNT(*) FROM dim_producto;
SELECT COUNT(*) FROM dim_tiempo;
SELECT COUNT(*) FROM fact_ventas;
```

Objetivo didáctico:

* Confirmar que hay **hechos** (ventas) y **dimensiones** (cliente, producto, tiempo).
* Introducir el modelo estrella y el propósito analítico.

## 3.2 Segmentación de clientes con K-Means

**Idea clave**: en lugar de clasificar a mano, dejamos que el algoritmo agrupe clientes por similitud.

1. Construir variables (features) por cliente:

    * `frecuencia_compras`: cuántas compras ha hecho.
    * `total_gastado`: cuánto dinero ha gastado.

2. Convertir a vector numérico y ejecutar K-Means (k=3).

Consultas (ya generadas en `initdb/10_kmeans.sql`):

```sql
SELECT * FROM cliente_features LIMIT 10;

SELECT
  cluster_id,
  COUNT(*) AS num_clientes,
  AVG(features[1]) AS avg_frecuencia,
  AVG(features[2]) AS avg_total_gastado
FROM cliente_clusters
GROUP BY cluster_id
ORDER BY cluster_id;
```

Objetivo didáctico:

* K-Means “mueve” centros (centroides) hasta que cada cliente queda asignado al centro más cercano.
* Los clusters no tienen significado “por defecto”: se interpretan por sus promedios (frecuencia y gasto).

## 3.3 Market Basket Analysis con FP-Growth

**Idea clave**: detectar “si compras A, suele aparecer B”.

En este dataset, para que existan “cestas” con varios productos, agrupamos transacciones por **fecha** (todas las compras del día). Eso genera sesiones con 1–3 categorías.

Consultas (ya generadas en `initdb/20_fp_growth.sql`):

```sql
SELECT * FROM transacciones_agrupadas LIMIT 10;

SELECT
  producto_antecedente,
  producto_consecuente,
  support,
  confidence,
  lift
FROM (
  SELECT
    dp1.nombre AS producto_antecedente,
    dp2.nombre AS producto_consecuente,
    r.support,
    r.confidence,
    r.lift
  FROM reglas_asociacion r
  LEFT JOIN dim_producto dp1 ON r.antecedent[1] = dp1.producto_id
  LEFT JOIN dim_producto dp2 ON r.consequent[1] = dp2.producto_id
) q
ORDER BY confidence DESC, support DESC
LIMIT 10;
```

Objetivo didáctico:

* **support**: qué porcentaje de sesiones contiene (A y B).
* **confidence**: probabilidad de B si aparece A.
* **lift**: cuánto mejora B respecto al azar (>1 indica asociación positiva).

## 3.4 Predicción de re-compra con Regresión Logística

**Idea clave**: estimar probabilidad de re-compra (0/1) con variables de comportamiento.

Variables:

* frecuencia_total
* gasto_total
* dias_desde_ultima

Target (didáctico):

* `1` si el cliente hace otra compra dentro de 30 días desde su primera compra.

Consultas (ya generadas en `initdb/30_logregr.sql`):

```sql
SELECT * FROM modelo_recompra;

SELECT
  AVG((prediction = target)::INT)::NUMERIC(10,3) AS accuracy
FROM predicciones_recompra
JOIN recompra_input USING (cliente_id);

SELECT cliente_id, probability
FROM predicciones_recompra
ORDER BY probability DESC
LIMIT 15;
```

Objetivo didáctico:

* La regresión logística aprende “pesos” para las variables.
* Devuelve una **probabilidad**; luego se decide clase 0/1 con un umbral (por defecto 0.5).

## 5. Solución de problemas

1. pgAdmin no conecta:

    * Espera a que el contenedor `postgres` esté healthy.
    * Host en pgAdmin: `postgres` (no `localhost`), porque están en la misma red de Docker.

2. MADlib no aparece:

    * Asegúrate de estar usando PostgreSQL 15 y una imagen con MADlib preinstalado.
    * Revisa `SELECT madlib.version();`
