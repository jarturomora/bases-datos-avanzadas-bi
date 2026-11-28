-- CONEXIÓN A. No ejecutes el archivo completo: usa un bloque cuando lo indique
-- la tabla de pasos de la práctica y alterna con la conexión B.

-- Antes de las rondas: comprueba que el PID difiere del de B.
SELECT pg_backend_pid() AS sesion_a;

-- RONDA 1 · READ COMMITTED

-- Paso 0 · Restablece el precio con ambas sesiones fuera de transacción.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 30.00
WHERE id_medicamento = 1;
COMMIT;

-- Pasos 1 y 2 · Abre una transacción y cambia el precio.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 40.00
WHERE id_medicamento = 1;

-- Paso 5 · Confirma después de la primera lectura de B (paso 4).
COMMIT;

-- RONDA 2 · REPEATABLE READ

-- Paso 0 · Restablece el precio cuando B haya cerrado la primera ronda.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 30.00
WHERE id_medicamento = 1;
COMMIT;

-- Pasos 1 y 2 · Abre una transacción y cambia el precio.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 40.00
WHERE id_medicamento = 1;

-- Paso 5 · Confirma después de la primera lectura de B (paso 4).
COMMIT;

-- Limpieza final, solo cuando B haya ejecutado COMMIT.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 30.00
WHERE id_medicamento = 1;
COMMIT;
