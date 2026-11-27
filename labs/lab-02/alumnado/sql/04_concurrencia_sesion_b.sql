-- CONEXIÓN B. No ejecutes el archivo completo: usa un bloque cuando lo indique
-- la tabla de pasos de la práctica y alterna con la conexión A.

-- B0 · El PID debe ser distinto del mostrado en A.
SELECT pg_backend_pid() AS sesion_b;

-- Ronda READ COMMITTED · B1, después de que A ejecute UPDATE.
BEGIN ISOLATION LEVEL READ COMMITTED;

-- B2: primera observación.
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

-- Espera al COMMIT de A. B3: segunda observación y cierre.
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;
COMMIT;

-- Espera a que A restablezca el precio y confirme la transacción.

-- Ronda REPEATABLE READ · B4, después del segundo UPDATE de A.
BEGIN ISOLATION LEVEL REPEATABLE READ;

-- B5: primera observación.
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

-- Espera al segundo COMMIT de A. B6: segunda observación y cierre.
SELECT precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;
COMMIT;
