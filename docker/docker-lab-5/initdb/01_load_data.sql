-- 01_load_data.sql
-- Carga el CSV retail_sales_dataset.csv en una tabla staging y lo transforma al esquema estrella.
-- Se asume que el CSV está montado en /data/retail_sales_dataset.csv (ver docker-compose.yml).

-- 1) Staging
DROP TABLE IF EXISTS staging_retail;
CREATE TABLE staging_retail (
  transaction_id INT,
  fecha DATE,
  customer_id TEXT,
  gender TEXT,
  edad INT,
  product_category TEXT,
  cantidad INT,
  price_per_unit DECIMAL(10,2),
  total_amount DECIMAL(10,2)
);

COPY staging_retail(transaction_id, fecha, customer_id, gender, edad, product_category, cantidad, price_per_unit, total_amount)
FROM '/data/retail_sales_dataset.csv'
DELIMITER ',' CSV HEADER;

-- 2) Dimensión tiempo (DISTINCT por fecha)
INSERT INTO dim_tiempo (fecha, dia_semana, mes, trimestre, anio)
SELECT DISTINCT
  sr.fecha,
  TRIM(TO_CHAR(sr.fecha, 'Day'))   AS dia_semana,
  TRIM(TO_CHAR(sr.fecha, 'Month')) AS mes,
  EXTRACT(QUARTER FROM sr.fecha)::INT AS trimestre,
  EXTRACT(YEAR FROM sr.fecha)::INT    AS anio
FROM staging_retail sr
ON CONFLICT (fecha) DO NOTHING;

-- 3) Dimensión cliente (Customer ID como "nombre" del laboratorio)
--    ciudad no está en el dataset, se deja NULL.
INSERT INTO dim_cliente (nombre, edad, genero, ciudad)
SELECT DISTINCT
  sr.customer_id::VARCHAR,
  sr.edad,
  sr.gender,
  NULL
FROM staging_retail sr
ON CONFLICT DO NOTHING;

-- 4) Dimensión producto (se modela por categoría de producto)
--    precio: promedio de price_per_unit por categoría
INSERT INTO dim_producto (nombre, categoria, precio)
SELECT
  sr.product_category,
  sr.product_category,
  AVG(sr.price_per_unit)::DECIMAL(10,2) AS precio
FROM staging_retail sr
GROUP BY sr.product_category
ON CONFLICT DO NOTHING;

-- 5) Hechos (relacionando claves)
-- Para evitar duplicados en reinicios, se borra la tabla de hechos antes de recargar.
TRUNCATE TABLE fact_ventas;

INSERT INTO fact_ventas(cliente_id, producto_id, tiempo_id, cantidad, monto)
SELECT
  dc.cliente_id,
  dp.producto_id,
  dt.tiempo_id,
  sr.cantidad,
  sr.total_amount
FROM staging_retail sr
JOIN dim_cliente  dc ON dc.nombre = sr.customer_id::VARCHAR
JOIN dim_producto dp ON dp.nombre = sr.product_category
JOIN dim_tiempo   dt ON dt.fecha  = sr.fecha;

-- 6) Verificación rápida
-- (Puedes comentar estas consultas si no quieres salida en logs)
DO $$
BEGIN
  RAISE NOTICE 'dim_cliente: %',  (SELECT COUNT(*) FROM dim_cliente);
  RAISE NOTICE 'dim_producto: %', (SELECT COUNT(*) FROM dim_producto);
  RAISE NOTICE 'dim_tiempo: %',   (SELECT COUNT(*) FROM dim_tiempo);
  RAISE NOTICE 'fact_ventas: %',  (SELECT COUNT(*) FROM fact_ventas);
END $$;
