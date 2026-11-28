-- CONEXIÓN B. No ejecutes el archivo completo: usa un bloque cuando lo indique
-- la tabla de pasos de la práctica y alterna con la conexión A.

-- Antes de las rondas: comprueba que el PID difiere del de A.
SELECT pg_backend_pid() AS sesion_b;

-- RONDA 1 · READ COMMITTED

-- Paso 3 · Después del UPDATE de A (paso 2).
BEGIN ISOLATION LEVEL READ COMMITTED;

-- Paso 4 · Primera lectura. Pasa a A para el paso 5.
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

-- Paso 6 · Segunda lectura, después del COMMIT de A (paso 5).
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

-- Paso 7 · Cierra la transacción.
COMMIT;

-- RONDA 2 · REPEATABLE READ

-- Paso 3 · Después del UPDATE de A (paso 2 de esta ronda).
BEGIN ISOLATION LEVEL REPEATABLE READ;

-- Paso 4 · Primera lectura. Pasa a A para el paso 5.
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

-- Paso 6 · Segunda lectura, después del COMMIT de A (paso 5).
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

-- Paso 7 · Cierra la transacción.
COMMIT;
