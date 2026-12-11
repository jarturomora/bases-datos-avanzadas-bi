# Laboratorio 3: Procesamiento transaccional y recuperación en sistemas bancarios

## Planteamiento del ejercicio

Una entidad bancaria requiere garantizar la integridad absoluta de sus operaciones financieras incluso ante errores de aplicación, alta concurrencia, corrupción lógica de datos o caídas abruptas del servidor. Para lograrlo, se debe implementar y validar un esquema transaccional en PostgreSQL que cumpla estrictamente las propiedades **ACID** (*Atomicity, Consistency, Isolation, Durability*), aplicando técnicas avanzadas del motor:

- Transacciones anidadas mediante puntos de guardado (`SAVEPOINT`) y *rollback* parcial.
- Control de concurrencia con niveles de aislamiento (`READ COMMITTED` frente a `SERIALIZABLE`).
- Archivado continuo de registros de escritura anticipada (**WAL**, *Write-Ahead Logging*).
- Recuperación ante desastres en un instante exacto (**PITR**, *Point-in-Time Recovery*).
- Detección y gestión resiliente de interbloqueos (*deadlocks*) con *backoff* exponencial.
- Verificación de durabilidad mediante *WAL replay* tras una caída forzada.

## Dataset y modelo de datos

- **Origen:** [*Bank Account Fraud Dataset (NeurIPS 2022)*](https://www.kaggle.com/datasets/sgpjesus/bank-account-fraud-dataset-neurips-2022) — Tablas adaptadas al dominio transaccional bancario.
- **Esquema adaptado (`banca`):**
  - `clientes`: perfiles de clientes inspirados en atributos del dataset (grupo de edad, decil de ingresos, puntuación de riesgo crediticio, tipo de empleo e indicador histórico de fraude).
  - `cuentas`: cuentas bancarias asociadas a un cliente, con restricción de consistencia `CHECK (saldo >= 0)` y estado operativo (`activa`, `bloqueada`, `cerrada`).
  - `transacciones`: registro completo de transferencias, ajustes, comisiones y reembolsos con importe positivo (`CHECK (monto > 0)`), estado y marca de operación sospechosa.
  - `auditoria_operaciones`: bitácora para trazar reversiones parciales, fallos controlados y reintentos por *deadlock*.

```mermaid
erDiagram
    CLIENTES ||--o{ CUENTAS : posee
    CUENTAS ||--o{ TRANSACCIONES : origina
    CUENTAS ||--o{ TRANSACCIONES : recibe
    CLIENTES {
        integer cliente_id PK
        varchar nombre
        integer grupo_edad
        numeric nivel_ingresos
        integer score_riesgo_credito
        varchar tipo_empleo
        boolean flag_fraude_historico
        date fecha_alta
    }
    CUENTAS {
        integer cuenta_id PK
        integer cliente_id FK
        varchar iban UK
        varchar tipo_cuenta
        numeric saldo
        varchar estado
        timestamptz actualizado_en
    }
    TRANSACCIONES {
        bigint transaccion_id PK
        integer cuenta_origen_id FK
        integer cuenta_destino_id FK
        numeric monto
        varchar tipo
        varchar estado
        boolean es_sospechosa
        timestamptz fecha_transaccion
        text descripcion
    }
    AUDITORIA_OPERACIONES {
        bigint auditoria_id PK
        bigint transaccion_id
        varchar evento
        text detalle
        timestamptz registrado_en
    }
```

---

## Tareas para realizar

La dinámica recomendada en cada tarea es **implementar/ejecutar → observar métricas y estados → validar invariantes** (en particular, la conservación del dinero: la suma total de saldos entre cuentas no debe variar cuando una transferencia falla o cuando se transfieren fondos internamente).

### Tarea 0. Configuración del entorno y carga inicial

**Objetivo:** disponer de una instancia PostgreSQL 16 operativa con soporte de archivado WAL y poblar el esquema `banca` con datos reproducibles.

1. Arranca el entorno Docker definido en [`docker/compose.yaml`](docker/compose.yaml) (PostgreSQL 16 + pgAdmin 4).
2. Comprueba que los parámetros necesarios para las tareas posteriores están activos en el servidor (`wal_level = replica`, `archive_mode = on`, `archive_command` configurado y `deadlock_timeout = 1s`).
3. Crea la base de datos/esquema `banca` con sus cuatro tablas, claves foráneas, índices y restricciones `CHECK`.
4. Carga los datos iniciales adaptados: **1 000 clientes**, **2 000 cuentas** (incluyendo cuentas activas de prueba con saldo conocido y al menos una cuenta en estado `bloqueada`) y **10 000 transacciones** históricas.

**Validación esperada:**
- Verifica los recuentos exactos (`1 000`, `2 000`, `10 000`) y anota el saldo total inicial del sistema (`SUM(saldo)` en `banca.cuentas`), que actuará como **invariante de control** en las tareas siguientes.

---

### Tarea 1. Transacciones anidadas con atomicidad garantizada (`SAVEPOINT`)

**Objetivo:** distinguir entre un fallo recuperable dentro de una operación compuesta (*rollback* parcial) y un fallo crítico tras debitar fondos (reversión total automática), garantizando **Atomicidad (A)** y **Consistencia (C)**.

```mermaid
flowchart TD
    B[BEGIN] --> D[Débito cuenta origen<br/>y abono destino principal]
    D --> SP[SAVEPOINT]
    SP --> O[Subpaso opcional]
    O -->|Fallo controlado| RB[ROLLBACK TO SAVEPOINT]
    RB --> C[COMMIT operación principal]
```

1. **Escenario A — *Rollback* parcial con `SAVEPOINT`:**
   - Inicia una transacción (`BEGIN`) que ejecute una transferencia válida entre dos cuentas activas e inserte su registro en `transacciones`.
   - Crea un punto de guardado (`SAVEPOINT`), intenta un subpaso adicional sobre una cuenta en estado `bloqueada` (por ejemplo, un cargo o comisión adicional) y, al detectar la condición de error de negocio, ejecuta `ROLLBACK TO SAVEPOINT` y `RELEASE SAVEPOINT`.
   - Registra el incidente en `auditoria_operaciones` y confirma (`COMMIT`) la transacción principal.
   - **Comprueba:** la transferencia principal se aplicó, el subpaso quedó sin efecto y el saldo total del banco se mantiene intacto.
2. **Escenario B — Fallo tras debitar cuenta origen (reversión automática):**
   - Implementa un procedimiento almacenado en PL/pgSQL (bloque `BEGIN ... EXCEPTION` con subtransacción implícita y bloqueo `FOR UPDATE`) que debite la cuenta origen y, justo antes de abonar la cuenta destino, provoque o reciba un fallo en tres supuestos:
     1. Error simulado explícitamente tras el débito.
     2. Cuenta destino en estado `bloqueada`.
     3. Importe superior al saldo disponible (violación de `CHECK (saldo >= 0)`).
   - **Comprueba:** en los tres casos PostgreSQL revierte automáticamente el débito de la cuenta origen, deja constancia en `auditoria_operaciones` y conserva intacto el `SUM(saldo)` global.

---

### Tarea 2. Pruebas de concurrencia con niveles de aislamiento

**Objetivo:** medir el impacto de **Aislamiento (I)** en el rendimiento, los bloqueos y la tasa de conflictos al someter dos cuentas a alta contención paralela.

1. Prepara dos cuentas activas con saldo inicial conocido (por ejemplo, `50 000.00` cada una; suma invariante = `100 000.00`).
2. Ejecuta una carga concurrente de **1 000 transferencias paralelas** de importe fijo entre ambas cuentas en ambos sentidos (por ejemplo, `10` clientes simultáneos × `100` transacciones cada uno usando `pgbench` o varios clientes en paralelo), actualizando las cuentas en orden canónico de identificador para aislar los efectos del nivel de aislamiento frente a *deadlocks* por orden cruzado:
   - **Ronda 1:** `BEGIN ISOLATION LEVEL READ COMMITTED;`
   - **Ronda 2:** `BEGIN ISOLATION LEVEL SERIALIZABLE;`
3. Durante cada ronda, monitoriza los bloqueos en espera (`pg_locks WHERE NOT granted`), el rendimiento en transacciones por segundo (TPS), la latencia y el número de errores/reintentos de serialización (`SQLSTATE 40001`).

**Validación y análisis esperado:**
- Comprueba que en ambas rondas la suma `saldo(cuenta_1) + saldo(cuenta_2)` sigue siendo exactamente `100 000.00` y se contabilizan las `1 000` transferencias.
- Contrasta los resultados obtenidos y explica: ¿por qué `SERIALIZABLE` (mediante *Serializable Snapshot Isolation*) genera fallos de serialización que requieren reintento bajo alta contención mientras `READ COMMITTED` no? ¿En qué patrón de acceso (`SELECT` previo + cálculo en aplicación) `READ COMMITTED` habría perdido actualizaciones?

---

### Tarea 3. Recuperación usando WAL y PITR (*Point-in-Time Recovery*)

**Objetivo:** recuperar la base de datos ante una destrucción accidental de tabla sin perder las operaciones confirmadas hasta **un minuto antes del fallo**.

```mermaid
sequenceDiagram
    participant P as Primario (:5432)
    participant W as Archivo WAL
    participant R as Instancia PITR (:5433)
    P->>W: Archivado continuo (archive_mode=on)
    P->>P: Backup físico base (pg_basebackup)
    P->>P: Inserta transacciones válidas
    Note over P: Ventana temporal > 1 minuto
    P->>P: DROP TABLE banca.transacciones (T_fallo)
    P->>W: pg_switch_wal()
    R->>W: Restaura backup + WAL hasta (T_fallo - 1 min)
    R->>R: Promoción -> tabla transacciones recuperada
```

1. **Verificación del archivado WAL:** confirma que PostgreSQL está archivando segmentos WAL en `/var/lib/postgresql/wal_archive` (`SHOW archive_mode;`, `SELECT * FROM pg_stat_archiver;`).
2. **Backup base físico:** genera una copia consistente del clúster con `pg_basebackup` fuera del directorio de datos (`$PGDATA`).
3. **Actividad válida posterior al backup:** inserta un lote identificable de nuevas transferencias en `banca.transacciones`, anota la hora segura (`SELECT now();`) y espera algo más de 60 segundos antes de simular el incidente.
4. **Simulación del fallo:** registra la marca temporal exacta del desastre (`T_fallo`), ejecuta `DROP TABLE banca.transacciones CASCADE;` y fuerza el archivado del segmento WAL activo con `SELECT pg_switch_wal();`.
5. **Recuperación PITR (`T_fallo - 1 minuto`):**
   - Restaura el backup base en un directorio limpio de recuperación (en este contenedor Docker conviene levantarlo como instancia auxiliar en el puerto `5433` para no apagar el `PID 1` del contenedor).
   - Crea el archivo `recovery.signal` y configura en `postgresql.auto.conf` los parámetros `restore_command`, `recovery_target_time` apuntando a `T_fallo - 1 minuto`, `recovery_target_action = 'promote'` y `archive_mode = off`.
   - Arranca la instancia recuperada y espera a que complete la promoción (`pg_is_in_recovery() = false`).

**Validación esperada:**
- Compara el servidor principal (puerto `5432`, donde `banca.transacciones` ha desaparecido) con la instancia recuperada (puerto `5433`), verificando que existen tanto las `10 000` filas iniciales como las operaciones válidas insertadas antes del `DROP TABLE`.
- *(Al concluir esta tarea, reinicializa el esquema en el servidor principal antes de ejecutar las Tareas 4 y 5).*

---

### Tarea 4. Manejo de *deadlocks* en operaciones masivas

**Objetivo:** reproducir interbloqueos entre transacciones concurrentes y diseñar una estrategia automática de recuperación mediante reintentos con *backoff* exponencial.

1. **Generación intencional de *deadlocks*:**
   - Lanza dos sesiones concurrentes que ajusten el saldo entre las cuentas `10` y `20` en orden inverso, introduciendo una breve pausa (`pg_sleep`) entre el primer y el segundo `UPDATE`:
     - Sesión A: actualiza cuenta `10` -> pausa -> intenta actualizar cuenta `20`.
     - Sesión B: actualiza cuenta `20` -> pausa -> intenta actualizar cuenta `10`.
   - Observa cómo, transcurrido `deadlock_timeout` (`1s`), PostgreSQL detecta el ciclo y aborta una de las sesiones con `ERROR: deadlock detected` (`SQLSTATE 40P01`).
2. **Reintentos automáticos con *backoff* exponencial:**
   - Implementa un procedimiento o trabajador que ejecute el ajuste de saldos capturando `deadlock_detected` (`40P01`): al producirse el conflicto debe revertir limpiamente la transacción, registrar el reintento en `auditoria_operaciones`, esperar un tiempo creciente exponencialmente con un pequeño componente aleatorio (*jitter*, por ejemplo `0.10s`, `0.20s`, `0.40s`...) y reintentar la operación hasta completarla.
   - Ejecuta en paralelo múltiples ajustes con orden cruzado sobre las mismas cuentas.

**Validación y análisis esperado:**
- Verifica que todas las operaciones terminan completándose tras los reintentos registrados en `auditoria_operaciones` y que `saldo(10) + saldo(20)` conserva su valor inicial exacto.
- Explica además qué regla de diseño previene de raíz este tipo de *deadlock* sin depender únicamente de reintentos (ordenación canónica de bloqueos).

---

### Tarea 5. Auditoría de durabilidad postcaída (*WAL replay*)

**Objetivo:** comprobar empíricamente la **Durabilidad (D)** de las transacciones confirmadas frente a la **Atomicidad (A)** de las transacciones sin confirmar tras un apagado violento del motor.

1. **Preparar escenario de caída:** sobre tres cuentas de prueba con saldo conocido (por ejemplo, cuentas `30`, `31` y `32` con `10 000.00` cada una):
   - **Transferencia A (confirmada):** transfiere `500.00` de la cuenta `30` a la cuenta `31`, inserta su fila en `transacciones` y ejecuta **`COMMIT;`**.
   - **Transferencia B (en vuelo / no confirmada):** en otra sesión, inicia `BEGIN;`, debita `300.00` de la cuenta `32`, inserta una fila en `transacciones` y mantén la transacción abierta (`SELECT pg_sleep(120);`) **sin ejecutar `COMMIT`**.
2. **Forzar caída abrupta del servidor:** mientras la Transacción B sigue abierta en vuelo, interrumpe el proceso PostgreSQL de golpe sin apagado ordenado ni *checkpoint*:
   ```bash
   docker compose kill -s SIGKILL postgres
   ```
3. **Reinicio y auditoría de *WAL replay*:**
   - Vuelve a arrancar el contenedor (`docker compose up -d postgres`).
   - Revisa los registros del servidor (`docker compose logs postgres --tail 30`) para identificar la secuencia de recuperación automática (*WAL replay*: `database system was not properly shut down`, `redo starts at`, `redo done at`).
   - Consulta las cuentas `30`, `31` y `32`, la tabla `transacciones` y el saldo global.

**Validación esperada:**
- La **Transferencia A** (`COMMIT` previo a la caída) ha sobrevivido íntegra (`cuenta 30 = 9 500.00`, `cuenta 31 = 10 500.00`).
- La **Transferencia B** (sin `COMMIT`) ha quedado revertida (`cuenta 32 = 10 000.00` y su fila no existe en `transacciones`).
- El saldo global `SUM(saldo)` del banco se mantiene consistente.

---

## Entorno Docker (PostgreSQL 16 + pgAdmin 4)

### Requisitos

- Docker Desktop con Docker Compose.
- Navegador web para acceder a pgAdmin (opcional; todas las tareas pueden ejecutarse íntegramente desde consola con `psql`, `pgbench` y `pg_basebackup` dentro del contenedor).

> **Nota sobre puertos:** Este laboratorio usa los puertos locales `5432` (PostgreSQL) y `5050` (pgAdmin), al igual que `lab-02`. Si tienes `lab-02` en ejecución, detenlo antes con `docker compose down` desde su carpeta.

### Arrancar el entorno

Desde la raíz del repositorio:

```bash
cd labs/lab-03/docker
docker compose pull
docker compose up -d
docker compose ps
```

Credenciales preconfiguradas:

| Parámetro | Valor |
|---|---|
| Host (desde tu equipo) | `127.0.0.1:5432` |
| Host (entre contenedores) | `postgres:5432` |
| Base de datos | `banklab_db` |
| Usuario | `banklab` |
| Contraseña | `banklab` |
| pgAdmin | [http://127.0.0.1:5050](http://127.0.0.1:5050) (`PostgreSQL lab-03`) |

Para conectar por consola directamente con `psql`:

```bash
docker compose exec postgres psql -U banklab -d banklab_db
```

Para detener el entorno conservando volúmenes:

```bash
docker compose down
```

Para detener y borrar todos los datos, archivos WAL archivados y backups:

```bash
docker compose down -v
```
