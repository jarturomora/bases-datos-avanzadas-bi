# Laboratorio 2: Optimización Paralela de Cálculo de Rutas Dinámicas en Flotas de VehículosOptimización Paralela de Cálculo de Rutas Dinámicas en Flotas de Vehículos

> Herramientas requeridas: PostgreSQL, Docker, pgAdmin y WSL

## 1. Objetivo del laboratorio

En este laboratorio trabajarás con un escenario realista de **analítica de grandes volúmenes de datos** inspirado en el dataset **NYC TLC FHV (For-Hire Vehicles)**.

El objetivo es aprender a:

* Desplegar un entorno completo de bases de datos usando **Docker**.
* Generar un **dataset sintético** en formato **Parquet**.
* Diseñar una base de datos **particionada** en PostgreSQL.
* Cargar datos de forma eficiente.
* Ejecutar **consultas analíticas paralelas**.
* Comparar ejecución **serial vs paralela** mediante planes de ejecución.
* Utilizar **pgAdmin** como herramienta de análisis y depuración.

## 2. Requisitos previos

Antes de comenzar, asegúrate de cumplir lo siguiente:

* Se requiere de un entorno Linux
* Si se utiliza Microsoft Windows, se debe contar con [**WSL** instalado y funcionando](https://learn.microsoft.com/es-es/windows/wsl/install).
* [Docker Desktop](https://www.docker.com/) instalado.
* [Visual Studio Code (VS Code)](https://code.visualstudio.com/) instalado.
* [Extensión **Container Tools**](https://marketplace.visualstudio.com/items?itemName=ms-azuretools.vscode-containers) instalada en VS Code.
* Conocimientos básicos de SQL.

  > ⚠️ **Importante:**
  >
  > Cuando se utilice Windows, Este laboratorio debe ejecutarse **desde WSL**, no desde PowerShell. Los usuarios de Mac, deberían poder ejecutar el laboratorio si problema.

## 3. Estructura del proyecto

El repositorio del laboratorio tiene la siguiente estructura:

```text
docker-lab-2/
│
├── docker-compose.yml
│
├── data/
│   └── fhv_synth.parquet        # Se genera automáticamente
│
├── scripts/
│   ├── gen_parquet.py           # Generador de datos Parquet (100.000 filas)
│   └── load_parallel.sh         # Script principal del laboratorio
│
├── sql/
│   ├── 00_init.sql              # Esquema, tablespaces y particiones
│   ├── 02_queries.sql           # Consultas analíticas
│   └── 03_benchmark.sql         # Comparativa serial vs paralelo
```

## 4. Preparación del entorno

En este paso, debes abrir el proyecto en WSL o terminal Linux desde VS Code.

1. Abre **VS Code**.
2. Abre una ventana de terminal **WSL** (o Linux).
3. Abre la carpeta del laboratorio, por ejemplo:

    ```bash
    cd docker/docker-lab-2
    ```

## 5. Ejecución completa del laboratorio

Ahora, desde el terminal de VS Code, ejecuta el **script principal**, que automatiza todo el proceso. Primero, debemos asignar permisos de ejecución al script ejecutando el siguiente comando:

```bash
chmod +x scripts/load_parallel.sh
```

Unz vez que se le han dado permisos de ejecución al script, basta con ponerlo en operación con el siguiente comando:

```bash
./scripts/load_parallel.sh
```

> 💡**Para tener en cuenta:**
>
> La ejecución del script tarda varios minutos dependiendo de las capacidades de tu ordenador, así que se debe tener paciencia cuando se ejecute.

Este script realiza automáticamente:

1. Inicialización de los contenedores y generación del fichero Parquet.
2. Verificación de rutas (compatible con WSL).
3. Corrección de permisos para tablespaces.
4. Inicialización de la base de datos (esquema, particiones, índices).
5. Conversión **Parquet → CSV** usando DuckDB.
6. Carga de datos en PostgreSQL.
7. Validación del número total de filas y su distribución por partición.

Al finalizar la ejecución del script deberías ver algo similar a esto:

```text
total_filas | 100000
fhv_trips_p1 | xxxx
fhv_trips_p2 | xxxx
fhv_trips_p3 | xxxx
```

## 8. Acceso a pgAdmin

### 8.1. Abrir pgAdmin

Una vez que se termina la ejecución del script, ya tenemos todo el entorno listo para continuar Abre tu navegador y accede a la siguiente URL para abrir pgAdmin:

```text
http://localhost:8080
```

Credenciales:

* **Usuario:** `admin@example.com`
* **Contraseña:** `admin`

### 8.2. Registrar el servidor PostgreSQL

Una vez que estés en pgAdmin:

1. Clic derecho en **Servers → Register → Server**
2. Pestaña **General**

   * Name: `Postgres CMA`
3. Pestaña **Connection**

   * Host name/address: `pg`
   * Port: `5432`
   * Maintenance database: `cma`
   * Username: `postgres`
   * Password: `postgres`
   * Seleccionar "Save password".
4. Guarda la configuración.

## 9. Ejecución de consultas analíticas

Abre **Query Tool** en pgAdmin y ejecuta el contenido de:

```text
sql/02_queries.sql
```

Estas consultas permiten:

* Calcular la **densidad de vehículos por zona y franja de 15 minutos**.
* Analizar patrones espacio-temporales.
* Ver el impacto del particionado en consultas agregadas.

## 10. Análisis de paralelismo (benchmark)

Para analizar el rendimiento, ejecuta en **Query Tool**:

```text
sql/03_benchmark.sql
```

Este script ejecuta la misma consulta en dos modos:

* **Ejecución serial** (paralelismo desactivado).
* **Ejecución paralela** (grado 8).

### Qué debes observar en los planes de ejecución

* Aparición de nodos `Gather` o `Gather Merge`.
* Operadores `Parallel Seq Scan`.
* Valores de:

  * `Workers Planned`
  * `Workers Launched`
* Diferencias de tiempo total de ejecución.

## 11. Limpieza del entorno (opcional)

Para detener los contenedores y eliminar también los datos persistentes:

```bash
docker compose down -v
```

## 12. Resultados de aprendizaje esperados

Al finalizar el laboratorio deberías ser capaz de:

* Explicar cómo PostgreSQL ejecuta consultas en paralelo.
* Justificar el uso de **particionado por rangos**.
* Interpretar planes de ejecución reales.
* Comprender el impacto de la **pre-agregación**.
* Relacionar conceptos teóricos de paralelismo con una implementación práctica.

## 13. Notas importantes

* El dataset es **sintético**, pero reproduce patrones reales del [_New York City Taxi and Limousine Commission (NYC TLC)_](https://www.nyc.gov/site/tlc/about/tlc-trip-record-data.page).
* El tamaño (1.000.000 filas) está optimizado para uso docente.
* El laboratorio es **reproducible** y seguro (scripts idempotentes).
* Cuando se desee ejecutar nuevamente, se deben eliminar los contenedores y los volúmenes.
