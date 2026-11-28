-- PRÁCTICA DEL ALUMNADO
-- Ejecuta los bloques por separado. Los TODO hacen que este archivo no sea
-- ejecutable de principio a fin hasta completarlo.

-- ACTIVIDAD 1 · PARTICIONAMIENTO
CREATE TABLE vetlab.mascota_part (
    chip integer,
    nombre varchar(100),
    clinica varchar(30)
) PARTITION BY LIST (clinica);

CREATE TABLE vetlab.mascota_lleida
PARTITION OF vetlab.mascota_part
FOR VALUES IN ('Lleida');

-- TODO 1: crea las particiones de Toulouse y Oporto.
-- TODO 2: copia chip, nombre y clinica desde vetlab.mascota.
-- TODO 3: agrupa por tableoid::regclass y cuenta las filas.
-- TODO 4: explica el plan de la consulta siguiente.
EXPLAIN
SELECT *
FROM vetlab.mascota_part
WHERE clinica = 'Lleida';

-- ACTIVIDAD 2 · ÍNDICES Y PLANES
-- Antes del índice, guarda el plan y las filas por separado.
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;

SELECT * FROM vetlab.visita WHERE chip = 1500;

-- TODO 5: crea idx_visita_chip, un índice B-tree sobre visita(chip).
-- TODO 6: actualiza las estadísticas de vetlab.visita.

EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;

-- Compara el conjunto de filas con el resultado previo al índice.
SELECT * FROM vetlab.visita WHERE chip = 1500;

-- ACTIVIDAD 3 · TRANSACCIONES
SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;

BEGIN;
-- TODO 7: cambia el importe de la visita 1 a 75.
-- TODO 8: marca como pagada la visita 1.
SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;
ROLLBACK;

SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;

BEGIN;
-- TODO 9: repite ambos UPDATE.
SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;
-- TODO 10: confirma la transacción.

SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;

-- Reset opcional para repetir la actividad 3.
-- UPDATE vetlab.visita
-- SET importe = 50.00, pagada = false
-- WHERE id_visita = 1;
