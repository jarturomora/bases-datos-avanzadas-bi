-- TAREA 0 · INICIALIZACIÓN DEL ESQUEMA BANCARIO Y DATOS ADAPTADOS
-- Origen conceptual: Bank Account Fraud Dataset (NeurIPS 2022)
-- ADVERTENCIA: reinicia únicamente el esquema banca en banklab_db.

DROP SCHEMA IF EXISTS banca CASCADE;
CREATE SCHEMA banca;

CREATE TABLE banca.clientes (
    cliente_id integer PRIMARY KEY,
    nombre varchar(120) NOT NULL,
    grupo_edad integer NOT NULL,
    nivel_ingresos numeric(4,2) NOT NULL
        CHECK (nivel_ingresos >= 0.10 AND nivel_ingresos <= 0.90),
    score_riesgo_credito integer NOT NULL
        CHECK (score_riesgo_credito BETWEEN 300 AND 850),
    tipo_empleo varchar(4) NOT NULL
        CHECK (tipo_empleo IN ('CA', 'CB', 'CC', 'CD', 'CE')),
    flag_fraude_historico boolean NOT NULL DEFAULT false,
    fecha_alta date NOT NULL
);

CREATE TABLE banca.cuentas (
    cuenta_id integer PRIMARY KEY,
    cliente_id integer NOT NULL REFERENCES banca.clientes(cliente_id),
    iban varchar(34) UNIQUE NOT NULL,
    tipo_cuenta varchar(20) NOT NULL
        CHECK (tipo_cuenta IN ('corriente', 'ahorro', 'nomina')),
    saldo numeric(14,2) NOT NULL CHECK (saldo >= 0),
    estado varchar(15) NOT NULL DEFAULT 'activa'
        CHECK (estado IN ('activa', 'bloqueada', 'cerrada')),
    actualizado_en timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE banca.transacciones (
    transaccion_id bigserial PRIMARY KEY,
    cuenta_origen_id integer REFERENCES banca.cuentas(cuenta_id),
    cuenta_destino_id integer REFERENCES banca.cuentas(cuenta_id),
    monto numeric(14,2) NOT NULL CHECK (monto > 0),
    tipo varchar(20) NOT NULL
        CHECK (tipo IN ('transferencia', 'ajuste', 'comision', 'reembolso')),
    estado varchar(20) NOT NULL
        CHECK (estado IN ('pendiente', 'completada', 'revertida', 'fallida')),
    es_sospechosa boolean NOT NULL DEFAULT false,
    fecha_transaccion timestamptz NOT NULL DEFAULT now(),
    descripcion text
);

CREATE TABLE banca.auditoria_operaciones (
    auditoria_id bigserial PRIMARY KEY,
    transaccion_id bigint,
    evento varchar(60) NOT NULL,
    detalle text,
    registrado_en timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX idx_cuentas_cliente ON banca.cuentas (cliente_id);
CREATE INDEX idx_transacciones_origen ON banca.transacciones (cuenta_origen_id);
CREATE INDEX idx_transacciones_destino ON banca.transacciones (cuenta_destino_id);
CREATE INDEX idx_transacciones_fecha ON banca.transacciones (fecha_transaccion);

-- Carga determinista de 1 000 clientes
INSERT INTO banca.clientes (
    cliente_id,
    nombre,
    grupo_edad,
    nivel_ingresos,
    score_riesgo_credito,
    tipo_empleo,
    flag_fraude_historico,
    fecha_alta
)
SELECT
    serie,
    'Cliente ' || lpad(serie::text, 4, '0'),
    20 + ((serie % 6) * 10),
    (0.1 + ((serie % 9) * 0.1))::numeric(4,2),
    350 + ((serie * 17) % 480),
    CASE serie % 5
        WHEN 0 THEN 'CA'
        WHEN 1 THEN 'CB'
        WHEN 2 THEN 'CC'
        WHEN 3 THEN 'CD'
        ELSE 'CE'
    END,
    (serie % 67 = 0),
    DATE '2022-01-01' + (serie % 730)
FROM generate_series(1, 1000) AS g(serie);

-- Carga determinista de 2 000 cuentas
-- Cuentas de prueba reservadas:
--   1 y 2: 50 000.00 (Tarea 1 y Tarea 2)
--   3:      1 000.00 (Tarea 1)
--   4:        500.00 bloqueada (Tarea 1 prueba fallo de cuenta bloqueada)
--   10, 20: 10 000.00 (Tarea 4 deadlocks)
--   30, 31, 32: 10 000.00 (Tarea 5 crash recovery)
INSERT INTO banca.cuentas (
    cuenta_id,
    cliente_id,
    iban,
    tipo_cuenta,
    saldo,
    estado
)
SELECT
    serie,
    ((serie - 1) % 1000) + 1,
    'ES912100' || lpad(serie::text, 16, '0'),
    CASE serie % 3
        WHEN 0 THEN 'ahorro'
        WHEN 1 THEN 'corriente'
        ELSE 'nomina'
    END,
    CASE
        WHEN serie IN (1, 2) THEN 50000.00
        WHEN serie = 3 THEN 1000.00
        WHEN serie = 4 THEN 500.00
        WHEN serie IN (10, 20, 30, 31, 32) THEN 10000.00
        ELSE (1000.00 + ((serie % 50) * 100.00))::numeric(14,2)
    END,
    CASE WHEN serie = 4 THEN 'bloqueada' ELSE 'activa' END
FROM generate_series(1, 2000) AS g(serie);

-- Carga determinista de 10 000 transacciones históricas
INSERT INTO banca.transacciones (
    cuenta_origen_id,
    cuenta_destino_id,
    monto,
    tipo,
    estado,
    es_sospechosa,
    fecha_transaccion,
    descripcion
)
SELECT
    ((serie - 1) % 2000) + 1,
    ((serie + 36) % 2000) + 1,
    (10.00 + ((serie % 500) * 1.50))::numeric(14,2),
    CASE WHEN serie % 20 = 0 THEN 'ajuste' ELSE 'transferencia' END,
    'completada',
    (serie % 67 = 0),
    TIMESTAMPTZ '2025-01-01 00:00:00+00' + (serie * interval '15 minutes'),
    'Carga inicial histórica #' || serie
FROM generate_series(1, 10000) AS g(serie);

INSERT INTO banca.auditoria_operaciones (evento, detalle)
VALUES ('inicializacion_esquema', 'Carga inicial completada: 1000 clientes, 2000 cuentas, 10000 transacciones');

ANALYZE banca.clientes;
ANALYZE banca.cuentas;
ANALYZE banca.transacciones;
ANALYZE banca.auditoria_operaciones;

-- Comprobaciones iniciales
SELECT
    (SELECT count(*) FROM banca.clientes) AS clientes,
    (SELECT count(*) FROM banca.cuentas) AS cuentas,
    (SELECT count(*) FROM banca.transacciones) AS transacciones,
    (SELECT sum(saldo) FROM banca.cuentas) AS saldo_total_sistema;

SELECT cuenta_id, saldo, estado
FROM banca.cuentas
WHERE cuenta_id IN (1, 2, 3, 4, 10, 20, 30, 31, 32)
ORDER BY cuenta_id;
