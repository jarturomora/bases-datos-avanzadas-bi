-- SOLUCIONARIO DOCENTE · ACTIVIDAD 4: CONCURRENCIA Y AISLAMIENTO
-- Abre dos Query Tool independientes sobre vetlab_db con autocommit activado.
-- Ejecuta solo el bloque numerado en la sesión indicada y alterna A/B.
-- Empieza con ambas sesiones fuera de transacción.

-- 01 · A Y B · Ejecuta en ambas ventanas. Los PID deben ser distintos.
SELECT pg_backend_pid() AS pid;

-- RONDA 1 · READ COMMITTED

-- 02 · A · Confirma el precio inicial antes de empezar el experimento.
BEGIN;
UPDATE vetlab.medicamento SET precio = 30.00 WHERE id_medicamento = 1;
COMMIT;

-- 03 · A · Actualiza a 40.00 y deja la transacción abierta.
BEGIN;
UPDATE vetlab.medicamento SET precio = 40.00 WHERE id_medicamento = 1;

-- 04 · B · La primera lectura devuelve 30.00. El cambio de A sigue pendiente.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT precio FROM vetlab.medicamento WHERE id_medicamento = 1;

-- 05 · A · Confirma el cambio.
COMMIT;

-- 06 · B · La segunda consulta toma otra instantánea y devuelve 40.00.
-- Este cambio entre dos lecturas de la misma transacción es una lectura no repetible.
SELECT precio FROM vetlab.medicamento WHERE id_medicamento = 1;
COMMIT;

-- RONDA 2 · REPEATABLE READ

-- 07 · A · Con B fuera de transacción, confirma de nuevo el precio inicial.
BEGIN;
UPDATE vetlab.medicamento SET precio = 30.00 WHERE id_medicamento = 1;
COMMIT;

-- 08 · A · Actualiza a 40.00 y deja la transacción abierta.
BEGIN;
UPDATE vetlab.medicamento SET precio = 40.00 WHERE id_medicamento = 1;

-- 09 · B · La primera consulta fija la instantánea. Devuelve 30.00.
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT precio FROM vetlab.medicamento WHERE id_medicamento = 1;

-- 10 · A · Confirma el cambio.
COMMIT;

-- 11 · B · La segunda consulta conserva la instantánea y devuelve 30.00.
SELECT precio FROM vetlab.medicamento WHERE id_medicamento = 1;
COMMIT;

-- 12 · A · Con ambas transacciones cerradas, restaura el precio inicial.
BEGIN;
UPDATE vetlab.medicamento SET precio = 30.00 WHERE id_medicamento = 1;
COMMIT;
