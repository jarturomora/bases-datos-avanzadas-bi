-- CONEXIÓN A. No ejecutes el archivo completo: usa un bloque cuando lo indique
-- la tabla de pasos de la práctica y alterna con la conexión B.

-- A0 · Identifica la conexión.
SELECT pg_backend_pid() AS sesion_a;

-- Ronda READ COMMITTED · pasos A1 y A2.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 40.00
WHERE id_medicamento = 1;

-- Espera a que B complete sus pasos B1 y B2. Después, paso A3:
COMMIT;

-- Antes de REPEATABLE READ: ejecuta este reset confirmado con B sin transacción.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 30.00
WHERE id_medicamento = 1;
COMMIT;

-- Ronda REPEATABLE READ · pasos A4 y A5.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 40.00
WHERE id_medicamento = 1;

-- Espera a que B complete sus pasos B4 y B5. Después, paso A6:
COMMIT;

-- Limpieza final, solo cuando B haya ejecutado COMMIT.
BEGIN;
UPDATE vetlab.medicamento
SET precio = 30.00
WHERE id_medicamento = 1;
COMMIT;
