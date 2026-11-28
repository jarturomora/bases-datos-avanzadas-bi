# Laboratorio 2: Administración y Optimización con PostgreSQL

Laboratorio guiado de 60 minutos sobre particionamiento, índices, transacciones y
aislamiento. El caso representa una red de clínicas veterinarias en Lleida,
Toulouse y Oporto.

## Contenido

- [Práctica del alumnado](docs/practica-alumno.md).
- `sql/00_inicializacion.sql`: crea el esquema y los datos reproducibles.
- `sql/01_practica_alumno.sql`: bloques de partida con huecos para completar.
- `sql/03_concurrencia_sesion_a.sql`: bloques para la conexión A.
- `sql/04_concurrencia_sesion_b.sql`: bloques para la conexión B.
- `docker/compose.yaml`: PostgreSQL 16 y pgAdmin 4 para uso local.

## Requisitos

- Docker Desktop con Docker Compose.
- Un navegador web para acceder a pgAdmin.

## Arrancar pgAdmin

Con Docker Desktop en marcha, ejecuta estos comandos desde la raíz del repositorio **antes de la clase**.

```bash
cd labs/lab-02/alumnado/docker
docker compose pull
docker compose up -d
docker compose ps
```

pgAdmin arranca automáticamente cuando PostgreSQL está listo. Abre
[pgAdmin en el navegador](http://127.0.0.1:5050). La interfaz y la conexión
preconfigurada están disponibles sin introducir credenciales.

Si ya arrancaste una versión anterior del laboratorio, ejecuta
`docker compose -p docker down` desde esta carpeta antes de volver a
arrancar. El volumen anterior se conserva y el proyecto `lab02` usa un
volumen propio. Inicializa los datos en el nuevo proyecto.

## Usar pgAdmin

1. En **Servers**, expande **PostgreSQL lab-02** y **Databases**. Haz clic
   derecho sobre `vetlab_db` y selecciona **Query Tool**.
2. Si el laboratorio aún no está inicializado, abre
   [el script de inicialización](sql/00_inicializacion.sql) en Query Tool.
   Quita del editor la línea inicial `\set ON_ERROR_STOP on` y ejecuta
   el resto del script.
3. Sigue [la práctica](docs/practica-alumno.md) y ejecuta cada bloque por separado.
4. Para la actividad de concurrencia, abre dos ventanas de **Query Tool**
   sobre `vetlab_db`. Ejecuta `SELECT pg_backend_pid();` en ambas y comprueba
   que los identificadores son distintos antes de alternar los bloques A y B.

## Reiniciar el laboratorio

> **Advertencia:** el script elimina con `CASCADE` únicamente el esquema
> `vetlab` de la base de datos conectada y vuelve a crearlo. Verifica antes que
> estás conectado a la base de laboratorio.

Para reiniciar los datos, repite el paso de inicialización en **Query Tool**.
Para detener el entorno conservando los datos, ejecuta `docker compose down`
desde `labs/lab-02/alumnado/docker`.

## Diagramas

Los documentos usan Mermaid. GitHub y editores compatibles los renderizan de
forma nativa. Si la vista previa local no los muestra, consulta el Markdown en
GitHub o instala previamente un visor Markdown con soporte Mermaid.
