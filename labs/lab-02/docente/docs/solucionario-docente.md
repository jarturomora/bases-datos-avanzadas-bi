# Solucionario docente: Administración y Optimización con PostgreSQL

**Material docente · No distribuir junto con la ficha del alumnado**

Este documento es autónomo y sigue el orden de la
[práctica](../../alumnado/docs/practica-alumno.md). Ejecuta primero el
[script de inicialización](../../alumnado/sql/00_inicializacion.sql) en
una base exclusiva. Los recuentos, distribuciones y estados descritos como
esperados son deterministas. Los costes, tiempos, buffers y tipo exacto de plan
dependen del equipo, configuración y caché; no se aportan mediciones inventadas.

## Preparación y resultados iniciales

La inicialización crea en `vetlab`:

| Tabla | Filas |
|---|---:|
| `mascota` | 30 000 |
| `visita` | 100 000 |
| `medicamento` | 50 |

La visita 1 comienza con `importe = 50.00` y `pagada = false`; el medicamento 1
con `precio = 30.00`. El chip 1500 tiene varias visitas porque la asignación de
chips es cíclica. Se ejecuta `ANALYZE` tras la carga.

## 1. Particionamiento horizontal · 2 puntos

La solución completa también está en [el script docente](../sql/02_solucionario.sql).

```sql
CREATE TABLE vetlab.mascota_part (
    chip integer,
    nombre varchar(100),
    clinica varchar(30)
) PARTITION BY LIST (clinica);

CREATE TABLE vetlab.mascota_lleida
PARTITION OF vetlab.mascota_part FOR VALUES IN ('Lleida');

CREATE TABLE vetlab.mascota_toulouse
PARTITION OF vetlab.mascota_part FOR VALUES IN ('Toulouse');

CREATE TABLE vetlab.mascota_oporto
PARTITION OF vetlab.mascota_part FOR VALUES IN ('Oporto');

INSERT INTO vetlab.mascota_part (chip, nombre, clinica)
SELECT chip, nombre, clinica
FROM vetlab.mascota;

SELECT tableoid::regclass AS particion, count(*) AS filas
FROM vetlab.mascota_part
GROUP BY tableoid
ORDER BY tableoid::regclass::text;

EXPLAIN
SELECT * FROM vetlab.mascota_part WHERE clinica = 'Lleida';
```

Resultado esperado: 10 000 filas en cada partición. Con la configuración
habitual, el plan muestra únicamente `vetlab.mascota_lleida`: PostgreSQL elimina
las otras particiones porque el predicado fija la clave de partición. Puede
aparecer un `Seq Scan` dentro de la partición, lo cual no contradice la poda.

```mermaid
flowchart TD
    P[mascota_part<br/>30 000] --> L[mascota_lleida<br/>10 000]
    P --> T[mascota_toulouse<br/>10 000]
    P --> O[mascota_oporto<br/>10 000]
```

Esto ilustra fragmentación horizontal local; no distribuye físicamente datos
entre servidores. No se necesita clave primaria. Si se añadiera una restricción
única o primaria a la tabla particionada, tendría que incluir `clinica`, la clave
de partición.

## 2. Índices y planes de ejecución · 3 puntos

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;

CREATE INDEX idx_visita_chip ON vetlab.visita (chip);
ANALYZE vetlab.visita;

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;
```

Antes del índice es habitual observar `Seq Scan`. Después, dado que hay pocas
filas para ese chip, es razonable un `Index Scan` o `Bitmap Heap Scan`, pero el
optimizador conserva libertad para elegir. La consulta devuelve las mismas filas
antes y después: un índice cambia el acceso, no la semántica.

Al corregir la tabla de observación:

- el rango `cost=inicial..total` es una estimación en unidades del planificador,
  no milisegundos;
- `Execution Time` es una medición real de esa ejecución, afectada por caché y
  carga;
- `shared hit` señala bloques encontrados en buffers compartidos y `shared read`
  bloques solicitados al sistema operativo, no garantiza acceso físico al disco;
- no deben sumarse ciegamente valores de nodos padre e hijo, que pueden solaparse.

El índice ocupa espacio y debe mantenerse en `INSERT`, `UPDATE` de la clave y
`DELETE`. Puede mejorar lecturas selectivas, pero añade escritura y trabajo de
mantenimiento. No se fuerza `enable_seqscan` porque se evalúa el plan real.

```mermaid
flowchart LR
    Q[Predicado por chip] --> A{Sin índice}
    A --> S[Posible Seq Scan]
    Q --> B{Con B-tree}
    B --> I[Posible Index o Bitmap Scan]
```

## 3. Transacciones y atomicidad · 2 puntos

```sql
SELECT id_visita, importe, pagada
FROM vetlab.visita WHERE id_visita = 1;

BEGIN;
UPDATE vetlab.visita SET importe = 75.00 WHERE id_visita = 1;
UPDATE vetlab.visita SET pagada = true WHERE id_visita = 1;
SELECT id_visita, importe, pagada FROM vetlab.visita WHERE id_visita = 1;
ROLLBACK;

SELECT id_visita, importe, pagada
FROM vetlab.visita WHERE id_visita = 1;

BEGIN;
UPDATE vetlab.visita SET importe = 75.00 WHERE id_visita = 1;
UPDATE vetlab.visita SET pagada = true WHERE id_visita = 1;
SELECT id_visita, importe, pagada FROM vetlab.visita WHERE id_visita = 1;
COMMIT;

SELECT id_visita, importe, pagada
FROM vetlab.visita WHERE id_visita = 1;
```

| Momento | Importe | Pagada |
|---|---:|---|
| Inicial | 50.00 | false |
| Dentro de la primera transacción | 75.00 | true |
| Después de `ROLLBACK` | 50.00 | false |
| Después de `COMMIT` | 75.00 | true |

`ROLLBACK` evidencia atomicidad: las operaciones de la unidad se deshacen en
conjunto. La persistencia visible tras `COMMIT` es coherente con la durabilidad,
pero no constituye una prueba ante caída; el laboratorio no detiene ni corrompe
el servidor.

Para repetir:

```sql
UPDATE vetlab.visita
SET importe = 50.00, pagada = false
WHERE id_visita = 1;
```

## 4. Concurrencia y aislamiento · 3 puntos

Abre dos ventanas independientes de Query Tool sobre `vetlab_db`. Sigue
los bloques numerados del [script docente de concurrencia](../sql/03_concurrencia_solucion.sql)
y ejecuta cada bloque en la ventana indicada. El primer bloque comprueba
que A y B tienen PID distintos.

### READ COMMITTED

| Paso | Sesión A | Sesión B |
|---:|---|---|
| 0 | Restablecer precio 30 y confirmar | Sin transacción abierta |
| 1 | `BEGIN;` | |
| 2 | `UPDATE ... SET precio = 40 ...;` | |
| 3 | | `BEGIN ISOLATION LEVEL READ COMMITTED;` |
| 4 | | `SELECT precio ...;` → 30 |
| 5 | `COMMIT;` | |
| 6 | | mismo `SELECT` → 40 |
| 7 | | `COMMIT;` |

Cada sentencia de `READ COMMITTED` obtiene una instantánea nueva. B no ve el
cambio sin confirmar, pero sí lo ve en la siguiente sentencia tras el `COMMIT`
de A: lectura no repetible.

### REPEATABLE READ

Tras restablecer el precio a 30 en una transacción confirmada, se repiten los
pasos con `BEGIN ISOLATION LEVEL REPEATABLE READ;` en B. Sus lecturas esperadas
son 30 y 30. La primera consulta relevante fija la instantánea, que permanece
estable hasta finalizar la transacción.

```mermaid
sequenceDiagram
    participant A as Sesión A
    participant B as Sesión B
    A->>A: BEGIN; precio = 40
    B->>B: BEGIN REPEATABLE READ
    B->>B: SELECT → 30
    A->>A: COMMIT
    B->>B: SELECT → 30
    B->>B: COMMIT
```

PostgreSQL trata `READ UNCOMMITTED` como `READ COMMITTED`, por lo que no permite
reproducir una lectura sucia real. `SELECT FOR UPDATE` bloquearía o cambiaría la
coordinación y no debe emplearse. Al final, ambas sesiones deben quedar fuera de
transacción y el precio debe restablecerse a 30 en una transacción confirmada.

## Rúbrica · 10 puntos

| Evidencia | Puntos |
|---|---:|
| Crea correctamente Toulouse y Oporto | 0.5 |
| Copia las 30 000 filas y demuestra 10 000 por partición | 0.75 |
| Identifica y explica la poda; distingue partición local de distribución | 0.75 |
| Registra planes reales antes y después con las métricas pedidas | 1.0 |
| Crea el índice, ejecuta `ANALYZE` y verifica las mismas filas | 0.75 |
| Interpreta acceso, coste/buffers/caché y mantenimiento del índice | 1.25 |
| Ejecuta correctamente recorrido con `ROLLBACK` y registra estados | 0.75 |
| Ejecuta recorrido con `COMMIT`; explica atomicidad y matiz de durabilidad | 1.25 |
| Usa dos PID y ejecuta en orden ambas rondas sin transacciones pendientes | 1.0 |
| Registra 30→40 y 30→30; explica aislamiento y ausencia de lectura sucia | 2.0 |
| **Total** | **10.0** |

## Guía de incidencias

| Problema | Diagnóstico y resolución |
|---|---|
| Los PID son iguales | Los editores comparten conexión. Crear dos conexiones físicas independientes. |
| Una sesión queda bloqueada | Revisar si se ejecutó `SELECT FOR UPDATE` o un paso fuera de orden; terminar con `ROLLBACK;` y reiniciar la ronda. |
| Hay una transacción abierta | Ejecutar `ROLLBACK;` en esa sesión antes de restablecer datos. En `psql`, observar el estado del prompt. |
| El índice ya existe | Ejecutar `DROP INDEX IF EXISTS vetlab.idx_visita_chip;` antes de repetir. |
| La tabla particionada ya existe | Ejecutar `DROP TABLE IF EXISTS vetlab.mascota_part CASCADE;` dentro del esquema de laboratorio. |
| Los tiempos no mejoran | Es válido: caché, carga y planificación influyen. Evaluar acceso, coste y buffers, no una mejora temporal obligatoria. |
| Aparecen lecturas distintas a las esperadas | Confirmar que el reset a 30 terminó con `COMMIT`, que B hizo su primera lectura antes del `COMMIT` de A y que se eligió el aislamiento correcto. |

## Alcance

El laboratorio no implementa replicación, 2PC, funciones hash ni despliegue
multinodo. El particionamiento es local y la prueba de transacciones no simula
fallos de almacenamiento.
