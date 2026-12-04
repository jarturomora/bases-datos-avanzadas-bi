-- SOLUCIONARIO DOCENTE · ACTIVIDADES 1 A 3
-- Actividad 4: sigue 03_concurrencia_solucion.sql en dos sesiones independientes.

-- ACTIVIDAD 1 · PARTICIONAMIENTO POR CLÍNICA
-- Si se repite el bloque, se elimina la tabla de práctica y sus particiones.
-- La tabla origen vetlab.mascota se conserva.
DROP TABLE IF EXISTS vetlab.mascota_part CASCADE;

-- LIST asigna las filas a particiones según valores concretos de clinica.
CREATE TABLE vetlab.mascota_part (
    chip integer,
    nombre varchar(100),
    clinica varchar(30)
) PARTITION BY LIST (clinica);

-- Cada partición admite el valor indicado en FOR VALUES IN.
CREATE TABLE vetlab.mascota_lleida
PARTITION OF vetlab.mascota_part
FOR VALUES IN ('Lleida');

CREATE TABLE vetlab.mascota_toulouse
PARTITION OF vetlab.mascota_part
FOR VALUES IN ('Toulouse');

CREATE TABLE vetlab.mascota_oporto
PARTITION OF vetlab.mascota_part
FOR VALUES IN ('Oporto');

-- Insertamos en la tabla padre. PostgreSQL enruta cada fila a su partición.
INSERT INTO vetlab.mascota_part (chip, nombre, clinica)
SELECT chip, nombre, clinica
FROM vetlab.mascota;

-- tableoid identifica la tabla física de cada fila. regclass muestra su nombre
-- y el segundo cast permite ordenarlo alfabéticamente. Esperamos 10 000 por sede.
SELECT tableoid::regclass AS particion, count(*) AS filas
FROM vetlab.mascota_part
GROUP BY tableoid
ORDER BY tableoid::regclass::text;

-- EXPLAIN muestra el plan estimado. El filtro por Lleida permite podar
-- Toulouse y Oporto. Un Seq Scan dentro de Lleida sigue siendo compatible con la poda.
EXPLAIN
SELECT *
FROM vetlab.mascota_part
WHERE clinica = 'Lleida';

-- ACTIVIDAD 2 · PLANES CON Y SIN ÍNDICE
-- Recuperamos el escenario inicial y actualizamos las estadísticas del planificador.
DROP INDEX IF EXISTS vetlab.idx_visita_chip;
ANALYZE vetlab.visita;

-- ANALYZE en EXPLAIN ejecuta la consulta y mide el plan real. Guarda este
-- primer plan y anota el tipo de acceso, las filas, el coste, el tiempo y los buffers.
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;

-- B-tree es el tipo predeterminado y permite buscar por igualdad de chip.
CREATE INDEX idx_visita_chip ON vetlab.visita (chip);
ANALYZE vetlab.visita;

-- Repetimos la misma consulta. Las filas deben coincidir y el acceso puede
-- cambiar. El coste estimado usa unidades del planificador. Compara los tiempos
-- de ejecución en milisegundos teniendo en cuenta el efecto de la caché.
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;

-- ACTIVIDAD 3 · ATOMICIDAD CON ROLLBACK Y COMMIT
-- Restablecemos la visita 1 y comprobamos el punto de partida: 50.00 y false.
UPDATE vetlab.visita
SET importe = 50.00, pagada = false
WHERE id_visita = 1;

SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;

-- Los dos cambios forman una unidad de trabajo. El SELECT dentro de la
-- transacción muestra los cambios de esta sesión: 75.00 y true.
BEGIN;
UPDATE vetlab.visita SET importe = 75.00 WHERE id_visita = 1;
UPDATE vetlab.visita SET pagada = true WHERE id_visita = 1;
SELECT id_visita, importe, pagada FROM vetlab.visita WHERE id_visita = 1;
-- ROLLBACK deshace los dos UPDATE. El SELECT posterior vuelve a mostrar 50.00 y false.
ROLLBACK;

SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;

-- Repetimos las mismas dos operaciones y confirmamos la transacción.
BEGIN;
UPDATE vetlab.visita SET importe = 75.00 WHERE id_visita = 1;
UPDATE vetlab.visita SET pagada = true WHERE id_visita = 1;
SELECT id_visita, importe, pagada FROM vetlab.visita WHERE id_visita = 1;
COMMIT;

-- Tras COMMIT, el SELECT muestra 75.00 y true. La actividad comprueba la
-- confirmación de los cambios. Una prueba de durabilidad requeriría simular un fallo.
SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;
