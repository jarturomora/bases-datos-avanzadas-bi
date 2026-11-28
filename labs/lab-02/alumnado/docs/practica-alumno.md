# Práctica: Administración y Optimización con PostgreSQL

**Material del alumnado · 60 minutos · 10 puntos**

## Objetivos

Al terminar podrás:

- aplicar particionamiento horizontal local;
- comparar planes de ejecución antes y después de crear un índice;
- comprobar el efecto de `ROLLBACK` y `COMMIT`;
- observar dos niveles de aislamiento con conexiones independientes.

La metodología de cada actividad es: **predecir → ejecutar → observar →
explicar**. Entrega las tablas de resultados y respuestas de 1 a 3 frases. Las
capturas son opcionales si copias la salida relevante.

## Requisitos y cronograma

Sigue la preparación del [README del laboratorio](../README.md). Necesitas los
archivos de `labs/lab-02/alumnado`, Docker Desktop y un navegador para abrir
[pgAdmin](http://127.0.0.1:5050).

| Fase | Minutos | Puntos |
|---|---:|---:|
| Inicialización | 5 | — |
| 1. Particionamiento horizontal | 10 | 2 |
| 2. Índices y planes | 15 | 3 |
| 3. Transacciones y atomicidad | 10 | 2 |
| 4. Concurrencia y aislamiento | 15 | 3 |
| Conclusiones | 5 | — |

## Modelo de datos

```mermaid
erDiagram
    MASCOTA ||--o{ VISITA : recibe
    MASCOTA {
        integer chip PK
        varchar nombre
        varchar clinica
    }
    VISITA {
        integer id_visita PK
        integer chip FK
        date fecha
        numeric importe
        boolean pagada
    }
    MEDICAMENTO {
        integer id_medicamento PK
        varchar nombre
        numeric precio
    }
```

## Inicialización · 5 minutos

En pgAdmin, abre **Query Tool** sobre `vetlab_db` y carga
`sql/00_inicializacion.sql`. Quita la línea inicial `\set ON_ERROR_STOP on`
del editor y ejecuta el resto. **El script elimina y vuelve a crear el esquema
`vetlab`. Verifica la conexión antes de ejecutarlo.** Comprueba los recuentos
y los estados iniciales que muestra al final.

No ejecutes `sql/01_practica_alumno.sql` de una vez: contiene huecos `TODO`.
Trabaja bloque a bloque.

## 1. Particionamiento horizontal · 10 minutos · 2 puntos

**Objetivo:** dividir lógicamente las mascotas por clínica y comprobar la poda
de particiones.

```mermaid
flowchart TD
    P[mascota_part] --> L[mascota_lleida<br/>Lleida]
    P --> T[mascota_toulouse<br/>Toulouse]
    P --> O[mascota_oporto<br/>Oporto]
```

1. Predice cuántas filas recibirá cada partición.
2. Ejecuta el código de partida:

```sql
CREATE TABLE vetlab.mascota_part (
    chip integer,
    nombre varchar(100),
    clinica varchar(30)
) PARTITION BY LIST (clinica);

CREATE TABLE vetlab.mascota_lleida
PARTITION OF vetlab.mascota_part
FOR VALUES IN ('Lleida');
```

3. Crea las particiones de Toulouse y Oporto.
4. Copia los datos con `INSERT INTO ... SELECT`, indicando explícitamente
   `chip`, `nombre` y `clinica`.
5. Comprueba la distribución agrupando por `tableoid::regclass`.
6. Ejecuta y observa:

```sql
EXPLAIN
SELECT *
FROM vetlab.mascota_part
WHERE clinica = 'Lleida';
```

| Partición | Filas observadas |
|---|---:|
| Lleida | |
| Toulouse | |
| Oporto | |

**Entrega:** pega la parte del plan que identifica las tablas consultadas. ¿Qué
particiones utiliza y por qué? ¿Este ejemplo reparte físicamente los datos entre
varios servidores?

## 2. Índices y planes de ejecución · 15 minutos · 3 puntos

**Objetivo:** interpretar cómo puede cambiar el acceso a `visita` con un índice.

```mermaid
flowchart LR
    Q[WHERE chip = 1500] --> S[Recorrido de la tabla]
    Q --> I[Búsqueda en B-tree]
    I --> F[Filas candidatas]
```

1. Predice el tipo de acceso sin un índice sobre `chip`.
2. Ejecuta la consulta y conserva el plan completo. Ejecuta también el
   `SELECT` sin `EXPLAIN` y guarda las filas para compararlas después.

```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM vetlab.visita WHERE chip = 1500;
```

3. Crea un índice B-tree llamado `idx_visita_chip` sobre `vetlab.visita(chip)`.
4. Ejecuta `ANALYZE vetlab.visita;` y repite exactamente la consulta.
5. Ejecuta de nuevo el `SELECT` sin `EXPLAIN` y verifica que devuelve el mismo
   conjunto de filas. El orden puede variar.

| Métrica | Antes | Después |
|---|---|---|
| Tipo de acceso | | |
| Coste estimado (rango) | | |
| Tiempo de ejecución | | |
| Buffers `shared hit/read` | | |
| Número de filas | | |

El coste no está expresado en milisegundos. Los buffers `read` tampoco prueban
por sí solos una lectura física del disco, y la caché puede afectar a los
tiempos. No sumes indiscriminadamente métricas repetidas en nodos padre e hijo.

**Entrega:** ¿qué cambio observas y qué coste de mantenimiento introduce el
índice cuando se insertan, actualizan o eliminan filas? El optimizador puede
elegir `Seq Scan`, `Index Scan` o `Bitmap Heap Scan`; razona sobre tu plan real,
sin exigir un tiempo concreto.

## 3. Transacciones y atomicidad · 10 minutos · 2 puntos

**Objetivo:** contrastar la cancelación y la confirmación de una unidad de
trabajo.

```mermaid
flowchart TD
    B[BEGIN] --> U[Dos UPDATE]
    U --> D{Decisión}
    D -->|ROLLBACK| R[Consultar estado]
    D -->|COMMIT| C[Consultar estado]
```

1. Consulta `importe` y `pagada` de la visita 1.
2. Inicia una transacción, cambia el importe a 75 y marca la visita como pagada.
3. Consulta dentro de la transacción, ejecuta `ROLLBACK` y vuelve a consultar.
4. Repite los cambios, esta vez con `COMMIT`, y consulta de nuevo.

| Momento | Importe | Pagada |
|---|---:|---|
| Inicial | | |
| Dentro de la primera transacción | | |
| Después de `ROLLBACK` | | |
| Después de `COMMIT` | | |

**Entrega:** ¿qué propiedad de las transacciones evidencia el primer recorrido?
¿Por qué observar datos después de `COMMIT` no equivale a probar su durabilidad
ante una caída del servidor?

Para repetir la actividad, restablece explícitamente la visita 1 a sus valores
iniciales indicados por `00_inicializacion.sql`.

## 4. Concurrencia y aislamiento · 15 minutos · 3 puntos

**Objetivo:** comparar `READ COMMITTED` y `REPEATABLE READ` en dos sesiones.

Abre dos conexiones independientes A y B a la misma base. Ejecuta en ambas:

```sql
SELECT pg_backend_pid();
```

Los valores deben ser distintos. Abre
`sql/03_concurrencia_sesion_a.sql` y
`sql/04_concurrencia_sesion_b.sql`, pero **nunca ejecutes los archivos completos**.
Alterna las ventanas siguiendo los números de paso de cada ronda.

```mermaid
sequenceDiagram
    participant A as Sesión A
    participant B as Sesión B
    A->>A: BEGIN y UPDATE
    B->>B: BEGIN y primera lectura
    A->>A: COMMIT
    B->>B: Segunda lectura y COMMIT
```

### Ronda 1: READ COMMITTED

Empieza con ambas sesiones fuera de transacción.

| Paso | Sesión A | Sesión B |
|---:|---|---|
| 0 | Restablece el precio inicial y confirma la transacción | |
| 1 | `BEGIN;` | |
| 2 | Cambia a 40 el precio del medicamento 1 | |
| 3 | | `BEGIN ISOLATION LEVEL READ COMMITTED;` |
| 4 | | Consulta el precio |
| 5 | `COMMIT;` | |
| 6 | | Repite la misma consulta |
| 7 | | `COMMIT;` |

### Ronda 2: REPEATABLE READ

Repite los pasos 0 a 7, usando los bloques de la segunda ronda. En el paso 3
ejecuta:

```sql
BEGIN ISOLATION LEVEL REPEATABLE READ;
```

| Nivel | Primera lectura B | Segunda lectura B | ¿Cambió? |
|---|---:|---:|---|
| `READ COMMITTED` | | | |
| `REPEATABLE READ` | | | |

**Entrega:** explica la diferencia entre ambas rondas. ¿Permite PostgreSQL una
lectura sucia real con `READ UNCOMMITTED`? No uses `SELECT FOR UPDATE`, ya que
cambiaría el experimento.

Al terminar, confirma o cancela cualquier transacción abierta y restablece el
precio inicial en una transacción confirmada.

## Conclusiones y entrega · 5 minutos

Entrega:

- las cuatro tablas de observaciones;
- la parte relevante de cada plan;
- una respuesta breve a cada pregunta en negrita;
- una conclusión de 2 o 3 frases que relacione diseño físico, rendimiento e
  integridad transaccional.
