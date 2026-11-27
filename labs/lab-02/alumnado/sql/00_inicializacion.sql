\set ON_ERROR_STOP on

-- ADVERTENCIA: reinicia únicamente el esquema de laboratorio vetlab.
DROP SCHEMA IF EXISTS vetlab CASCADE;
CREATE SCHEMA vetlab;

CREATE TABLE vetlab.mascota (
    chip integer PRIMARY KEY,
    nombre varchar(100) NOT NULL,
    clinica varchar(30) NOT NULL,
    CONSTRAINT mascota_clinica_check
        CHECK (clinica IN ('Lleida', 'Toulouse', 'Oporto'))
);

CREATE TABLE vetlab.visita (
    id_visita integer PRIMARY KEY,
    chip integer NOT NULL REFERENCES vetlab.mascota(chip),
    fecha date NOT NULL,
    importe numeric(10,2) NOT NULL,
    pagada boolean NOT NULL
);

CREATE TABLE vetlab.medicamento (
    id_medicamento integer PRIMARY KEY,
    nombre varchar(100) NOT NULL,
    precio numeric(10,2) NOT NULL
);

INSERT INTO vetlab.mascota (chip, nombre, clinica)
SELECT
    serie,
    'Mascota ' || serie,
    CASE (serie - 1) % 3
        WHEN 0 THEN 'Lleida'
        WHEN 1 THEN 'Toulouse'
        ELSE 'Oporto'
    END
FROM generate_series(1, 30000) AS g(serie);

INSERT INTO vetlab.visita (id_visita, chip, fecha, importe, pagada)
SELECT
    serie,
    ((serie - 1) % 30000) + 1,
    DATE '2024-01-01' + ((serie - 1) % 730),
    CASE WHEN serie = 1 THEN 50.00
         ELSE (20 + (serie % 181))::numeric(10,2)
    END,
    CASE WHEN serie = 1 THEN false ELSE serie % 3 <> 0 END
FROM generate_series(1, 100000) AS g(serie);

INSERT INTO vetlab.medicamento (id_medicamento, nombre, precio)
SELECT
    serie,
    'Medicamento ' || serie,
    CASE WHEN serie = 1 THEN 30.00
         ELSE (5 + serie * 1.25)::numeric(10,2)
    END
FROM generate_series(1, 50) AS g(serie);

ANALYZE vetlab.mascota;
ANALYZE vetlab.visita;
ANALYZE vetlab.medicamento;

-- Comprobaciones: deben devolver 30000, 100000 y 50.
SELECT
    (SELECT count(*) FROM vetlab.mascota) AS mascotas,
    (SELECT count(*) FROM vetlab.visita) AS visitas,
    (SELECT count(*) FROM vetlab.medicamento) AS medicamentos;

-- Estados necesarios para las actividades.
SELECT id_visita, importe, pagada
FROM vetlab.visita
WHERE id_visita = 1;

SELECT id_medicamento, precio
FROM vetlab.medicamento
WHERE id_medicamento = 1;

SELECT chip, count(*) AS numero_visitas
FROM vetlab.visita
WHERE chip = 1500
GROUP BY chip;
