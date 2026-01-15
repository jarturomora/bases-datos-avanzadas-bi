-- 00_init.sql
-- Crea extensión MADlib y el esquema estrella del laboratorio.
-- Nota: este script se ejecuta automáticamente al inicializar el contenedor (solo la primera vez).

\connect retail_dw

CREATE EXTENSION IF NOT EXISTS plpython3u;

-- Dimensiones
CREATE TABLE IF NOT EXISTS dim_cliente (
    cliente_id SERIAL PRIMARY KEY,
    nombre VARCHAR(100),
    edad INT,
    genero VARCHAR(10),
    ciudad VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS dim_producto (
    producto_id SERIAL PRIMARY KEY,
    nombre VARCHAR(100),
    categoria VARCHAR(50),
    precio DECIMAL(10, 2)
);

CREATE TABLE IF NOT EXISTS dim_tiempo (
    tiempo_id SERIAL PRIMARY KEY,
    fecha DATE UNIQUE,
    dia_semana VARCHAR(15),
    mes VARCHAR(15),
    trimestre INT,
    anio INT
);

-- Hechos
CREATE TABLE IF NOT EXISTS fact_ventas (
    venta_id SERIAL PRIMARY KEY,
    cliente_id INT REFERENCES dim_cliente(cliente_id),
    producto_id INT REFERENCES dim_producto(producto_id),
    tiempo_id INT REFERENCES dim_tiempo(tiempo_id),
    cantidad INT,
    monto DECIMAL(10, 2)
);

-- Índices recomendados para joins frecuentes en el laboratorio
CREATE INDEX IF NOT EXISTS idx_fact_cliente  ON fact_ventas(cliente_id);
CREATE INDEX IF NOT EXISTS idx_fact_producto ON fact_ventas(producto_id);
CREATE INDEX IF NOT EXISTS idx_fact_tiempo   ON fact_ventas(tiempo_id);
