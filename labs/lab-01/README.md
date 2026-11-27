# Laboratorio 1: Sistema de Intercambio de Datos Médicos

## Objetivo

Este laboratorio trabaja con XML, DTD, XPath, XQuery y MongoDB.

Al finalizar podrás:

- Definir la estructura de un XML mediante un DTD.
- Validar XML correctos e incorrectos.
- Consultar XML con XPath.
- Crear un informe HTML con XQuery.
- Ejecutar MongoDB en Docker.
- Conectar MongoDB Compass.
- Insertar y consultar documentos XML desde MongoDB.

## Contenido de `lab-01`

- `data/hospitales.dtd`: DTD externo.
- `data/pacientes-valido.xml`: XML que cumple el DTD.
- `data/pacientes-invalido.xml`: XML preparado con errores.
- `data/pacientes-corregido.xml`: versión corregida del XML inválido.
- `docker/compose.yaml`: configuración de MongoDB.
- `docker/mongo-init.js`: crea una colección vacía al iniciar MongoDB.

Las modificaciones de MongoDB se realizarán manualmente con consultas.

## 1. Instalar xmllint

### Windows con WSL

```bash
sudo apt update
sudo apt install -y libxml2-utils
xmllint --version
```

### macOS

```bash
brew install libxml2
xmllint --version
```

## 2. Conocer el DTD

El archivo `data/hospitales.dtd` describe qué elementos puede contener el XML.

Conceptos principales:

- `paciente`: representa a una persona.
- `datos_personales`: contiene nombre, edad y género.
- `historial_medico`: contiene uno o más diagnósticos.
- `diagnostico`: contiene fecha, enfermedad y tratamiento.
- `nivel_urgencia`: solo acepta `baja`, `media` o `alta`.
- `id_paciente`: identifica al paciente y es obligatorio.

## 3. Validar los documentos XML

Abre una terminal en la carpeta del laboratorio:

```bash
cd labs/lab-01/data
```

### XML válido

```bash
xmllint --valid --noout pacientes-valido.xml
```

No aparecerá ningún mensaje si el documento es válido.

### XML inválido

```bash
xmllint --valid --noout pacientes-invalido.xml
```

Este XML contiene dos errores deliberados:

- Falta el atributo obligatorio `id_paciente`.
- El valor `critica` no está permitido en `nivel_urgencia`.

### XML corregido

```bash
xmllint --valid --noout pacientes-corregido.xml
```

La corrección añade `id_paciente="HOSP-SEV-2026"` y cambia `critica` por `alta`.

## 4. Consultas XPath

Las consultas XPath permiten localizar datos dentro del XML.

Todos los pacientes mayores de 50 años:

```xpath
//paciente[datos_personales/edad > 50]
```

Resultado con `xmllint`:

```bash
xmllint --xpath "//paciente[datos_personales/edad > 50]" pacientes-valido.xml
```

Solo los nombres de esos pacientes:

```xpath
//paciente[datos_personales/edad > 50]/datos_personales/nombre
```

```bash
xmllint --xpath "//paciente[datos_personales/edad > 50]/datos_personales/nombre" pacientes-valido.xml
```

Número de diagnósticos de urgencia alta:

```xpath
count(//diagnostico[@nivel_urgencia="alta"])
```

```bash
xmllint --xpath 'count(//diagnostico[@nivel_urgencia="alta"])' pacientes-valido.xml
```

## 5. Consultas XQuery

### Instalar BaseX

#### Windows con WSL

```bash
sudo apt update
sudo apt install -y basex default-jre
basex -v
```

#### macOS

```bash
brew install basex
basex -v
```

### Crear el archivo XQuery

Crea `data/informe.xq` con:

```xquery
declare option output:method "html";

<html>
  <body>
    <pacientes>
      {
        for $p in doc("pacientes-valido.xml")//paciente
        return <li>{$p/datos_personales/nombre/text()}</li>
      }
    </pacientes>
    <total_diagnosticos>
      {count(doc("pacientes-valido.xml")//diagnostico)}
    </total_diagnosticos>
  </body>
</html>
```

Ejecuta el informe:

```bash
cd labs/lab-01/data
basex informe.xq
```

Guárdalo como HTML:

```bash
basex informe.xq > informe.html
```

## 6. Levantar MongoDB con Docker

Docker descarga MongoDB y crea un contenedor local. La configuración no inserta
datos automáticamente: tú insertarás el XML en el siguiente paso.

Desde la terminal:

```bash
cd labs/lab-01/docker
docker compose up -d
docker compose ps
```

El contenedor debe mostrar el estado `healthy`. Para detenerlo:

```bash
docker compose down
```

Para detenerlo y borrar los datos almacenados:

```bash
docker compose down -v
```

Credenciales locales:

- Usuario: `lab01`
- Contraseña: `lab01`
- Base de datos: `hospitales`
- Puerto: `27017`

## 7. Conectar a MongoDB

### Conectar con el shell

Desde la carpeta `docker`:

```bash
docker compose exec mongodb mongosh \
  "mongodb://lab01:lab01@localhost:27017/hospitales?authSource=admin"
```

Dentro del shell puedes comprobar las bases y colecciones:

```javascript
show dbs
use hospitales
show collections
```

### Conectar con MongoDB Compass

1. Inicia Docker Desktop.
2. Abre MongoDB Compass.
3. Selecciona **New Connection**.
4. Pega:

```text
mongodb://lab01:lab01@localhost:27017/hospitales?authSource=admin
```

5. Pulsa **Connect**.
6. Selecciona la base `hospitales`.
7. Abre la colección `documentos_xml`.

Si Compass se ejecuta en otro equipo, sustituye `localhost` por la dirección IP
del equipo donde se ejecuta Docker.

## 8. Insertar el XML desde una consulta

MongoDB no interpreta XML como un tipo XML. Por ello, el documento se almacena
como una cadena de texto dentro de un documento BSON.

Abre el shell de MongoDB o la pestaña **Mongosh** de Compass y ejecuta:

```javascript
use hospitales

db.documentos_xml.insertOne({
  nombre_archivo: "pacientes-practica.xml",
  tipo_documento: "xml",
  xml_data: `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE hospitales SYSTEM "hospitales.dtd">
<hospitales>
  <paciente id_paciente="HOSP-MAD-2026">
    <datos_personales>
      <nombre>María García López</nombre>
      <edad>62</edad>
      <genero>femenino</genero>
    </datos_personales>
    <historial_medico>
      <diagnostico nivel_urgencia="alta">
        <fecha>2026-10-18</fecha>
        <enfermedad>Neumonía bacteriana</enfermedad>
        <tratamiento>Administrar amoxicilina.</tratamiento>
      </diagnostico>
    </historial_medico>
  </paciente>
</hospitales>`
})
```

Comprueba que se insertó:

```javascript
db.documentos_xml.find()
```

## 9. Consultar los XML importados

Mostrar los documentos almacenados:

```javascript
db.documentos_xml.find()
```

Buscar por nombre de archivo:

```javascript
db.documentos_xml.find({
  nombre_archivo: "pacientes-practica.xml"
})
```

Buscar un paciente dentro del texto XML:

```javascript
db.documentos_xml.find({
  xml_data: /María García López/
})
```

El patrón entre barras puede buscar texto completo o parcial:

```javascript
db.documentos_xml.find({
  xml_data: /Neumonía bacteriana/
})
```

Contar documentos XML:

```javascript
db.documentos_xml.countDocuments({})
```

Mostrar solo el nombre y la longitud del XML:

```javascript
db.documentos_xml.aggregate([
  {
    $project: {
      _id: 0,
      nombre_archivo: 1,
      longitud: { $strLenBytes: "$xml_data" }
    }
  }
])
```

Eliminar el documento insertado:

```javascript
db.documentos_xml.deleteOne({
  nombre_archivo: "pacientes-practica.xml"
})
```

## Importante

- MongoDB busca texto dentro de `xml_data`; no ejecuta XPath.
- Para realizar filtros estructurados por edad o urgencia en MongoDB, el XML
  debería convertirse primero a BSON/JSON.
- Las tareas XML y MongoDB son complementarias: el XML conserva el formato
  original y MongoDB lo almacena como cadena para persistencia y búsquedas.
