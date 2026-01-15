# Laboratorio 5 – Machine Learning *In-Database* con PostgreSQL y MADlib

## Introducción y motivación general

En los sistemas de información empresariales, los datos suelen residir en **bases de datos relacionales**. Extraerlos continuamente hacia herramientas externas de análisis (Python, R, notebooks, etc.) introduce:

* Costes de transferencia de datos
* Riesgos de seguridad
* Duplicación de información
* Problemas de escalabilidad

**MADlib** propone un enfoque alternativo: Ejecutar algoritmos de *Machine Learning* directamente dentro del motor de base de datos, usando SQL.

En este laboratorio aprenderás a:

* Aplicar algoritmos clásicos de ML sin salir de PostgreSQL
* Entender cuándo tiene sentido el enfoque *in-database*
* Interpretar resultados analíticos en un contexto de negocio real

## Tecnologías utilizadas

* PostgreSQL 15
* MADlib 2.1
* pgAdmin 4
* Docker

## Dataset y modelo de datos

El dataset representa transacciones de un entorno **retail** y se carga automáticamente al iniciar el contenedor.

### Modelo estrella

* **dim_cliente**: información demográfica del cliente
* **dim_producto**: categorías de producto
* **dim_tiempo**: dimensión temporal
* **fact_ventas**: hechos de ventas (cantidad y monto)

Este modelo facilita:

* Análisis multidimensional
* Agregaciones eficientes
* Preparación de datos para algoritmos de ML

## Acceso y verificación del entorno

### Acceso

* pgAdmin: `http://localhost:8080`
* Base de datos: `retail_dw`
* Usuario / contraseña: `postgres / postgres`

### Verificación inicial

```sql
-- Validación de la correcta instalación de MADLib
SELECT madlib.version();
```

```sql
-- Conteo rápido del numero de filas en la tabla de hechos
SELECT COUNT(*) FROM fact_ventas;
```

Si ambas consultas funcionan, el entorno está correctamente configurado.

## Ejercicio 1 – Segmentación de clientes con K-Means++

### Motivación

En analítica de clientes, **no todos los clientes tienen el mismo valor ni el mismo comportamiento**. La segmentación permite:

* Identificar clientes de alto valor
* Detectar patrones de consumo
* Diseñar campañas diferenciadas

El algoritmo **K-Means** es una técnica no supervisada adecuada para este tipo de análisis exploratorio.

### Preparación de características

```sql
DROP VIEW IF EXISTS v_cliente_points;

CREATE VIEW v_cliente_points AS
SELECT
  dc.cliente_id,
  ARRAY[
    AVG(fv.monto)::double precision,
    SUM(fv.cantidad)::double precision
  ] AS points
FROM fact_ventas fv
JOIN dim_cliente dc ON fv.cliente_id = dc.cliente_id
GROUP BY dc.cliente_id;
```

Cada cliente queda representado como un vector numérico:

* Gasto medio
* Volumen total de compra

### Entrenamiento del modelo

```sql
DROP TABLE IF EXISTS km_clientes;

CREATE TABLE km_clientes AS
SELECT *
FROM madlib.kmeanspp(
  'v_cliente_points',
  'points',
  3,
  'madlib.squared_dist_norm2',
  'madlib.avg',
  20,
  0.001
);
```

### Asignación de clientes a clusters

```sql
SELECT
  p.cliente_id,
  (madlib.closest_column(
      k.centroids,
      p.points,
      'madlib.squared_dist_norm2'
   )).column_id AS cluster_id
FROM v_cliente_points p
CROSS JOIN km_clientes k
ORDER BY cluster_id;
```

## Ejercicio 2 – Regresión logística: clasificación de ventas

### Motivación

Muchas decisiones empresariales son **binarias**:

* ¿Una venta es alta o no?
* ¿Un cliente es prioritario?
* ¿Una transacción requiere una acción comercial?

La **regresión logística** permite modelar este tipo de problemas de clasificación.

### Preparación de los datos

```sql
DROP VIEW IF EXISTS v_ventas_logreg;

CREATE VIEW v_ventas_logreg AS
SELECT
  CASE WHEN monto > 100 THEN 1 ELSE 0 END AS compra_alta,
  cantidad::double precision,
  monto::double precision
FROM fact_ventas;
```

### Entrenamiento del modelo

```sql
DROP TABLE IF EXISTS logreg_model;

SELECT madlib.logregr_train(
  'v_ventas_logreg',
  'logreg_model',
  'compra_alta',
  'ARRAY[cantidad, monto]'
);
```

### Interpretación de los resultados

```sql
SELECT * FROM logreg_model;
```

#### ¿Qué representa esta tabla?

La tabla `logreg_model` contiene los **coeficientes del modelo de regresión logística**:

* **Intercept**: valor base del modelo
* **Coeficientes**: impacto de cada variable en la probabilidad de `compra_alta = 1`

#### Cómo interpretar los coeficientes

* Coeficiente **positivo** → la variable aumenta la probabilidad de compra alta
* Coeficiente **negativo** → la variable reduce esa probabilidad
* Cuanto mayor el valor absoluto, mayor el impacto

#### Interpretación crítica (clave del ejercicio)

En este caso, suele observarse que:

* `monto` tiene un coeficiente alto y positivo

Esto **no indica un buen modelo**, sino un **problema de diseño**:

* Se está usando `monto` para predecir si `monto > 100`
* El modelo aprende una relación trivial
* Este fenómeno se denomina **data leakage**

> 💡 El objetivo del ejercicio es aprender a **interpretar y cuestionar** un modelo, no solo a ejecutarlo.

## Ejercicio 3 – Reglas de asociación (Market Basket Analysis)

### Motivación

En retail es habitual preguntarse:

* ¿Qué productos se compran juntos?
* ¿Qué promociones cruzadas funcionan mejor?
* ¿Cómo mejorar recomendaciones?

Las **reglas de asociación** permiten detectar patrones de co-compra.

### Construcción de cestas de compra

Para que existan patrones, definimos una transacción como **cliente + mes**:

```sql
DROP VIEW IF EXISTS v_basket_items;

CREATE VIEW v_basket_items AS
SELECT DISTINCT
  (fv.cliente_id::text || '_' || TO_CHAR(dt.fecha, 'YYYY-MM')) AS trans_id,
  dp.categoria::text AS product
FROM fact_ventas fv
JOIN dim_producto dp ON fv.producto_id = dp.producto_id
JOIN dim_tiempo dt ON fv.tiempo_id = dt.tiempo_id;
```

### Generación de reglas de asociación

```sql
DROP TABLE IF EXISTS assoc_rules;

SELECT *
FROM madlib.assoc_rules(
  0.01,
  0.30,
  'trans_id',
  'product',
  'v_basket_items',
  NULL,
  TRUE,
  3,
  2,
  1
);
```

### Interpretación de los resultados

```sql
SELECT ruleid, pre, post, support, confidence, lift
FROM assoc_rules
ORDER BY lift DESC
LIMIT 20;
```

#### Significado de las métricas

* **Support**: frecuencia de la combinación en el dataset
* **Confidence**: probabilidad de `post` dado `pre`
* **Lift**:

  * > 1 → asociación positiva
  * = 1 → independencia
  * < 1 → asociación negativa

#### Ejemplo de interpretación

Regla:

* `{Clothing} → {Footwear}`
* Support = 0.08
* Confidence = 0.45
* Lift = 1.6

Interpretación:

* El 8 % de las transacciones contienen ambos productos
* El 45 % de quienes compran ropa también compran calzado
* La co-compra ocurre 1.6 veces más de lo esperado por azar

#### Advertencias importantes

* Reglas con soporte muy bajo pueden no ser estables
* Una alta confianza no implica utilidad si el lift es bajo
* La interpretación debe combinar **criterio estadístico y criterio de negocio**

## Conclusiones del laboratorio

Este laboratorio demuestra que:

* SQL puede utilizarse para Machine Learning avanzado
* El enfoque *in-database* es escalable y realista
* Ejecutar un algoritmo no es suficiente: **interpretar es clave**
