import os
import random
from datetime import datetime, timedelta

import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq

random.seed(42)

OUT_PATH = "/work/data/fhv_synth.parquet"
N = 1_000_000

# Dominio típico aproximado de LocationID en TLC (Taxi Zones): 1..265
PU_MIN, PU_MAX = 1, 266
DO_MIN, DO_MAX = 1, 266

base = datetime(2025, 1, 1, 0, 0, 0)

rows = []
for i in range(N):
    # distribuciones simples pero razonables
    pu = random.randint(PU_MIN, PU_MAX - 1)
    do = random.randint(DO_MIN, DO_MAX - 1)

    # timestamp aleatorio dentro de 30 días
    pickup = base + timedelta(seconds=random.randint(0, 30 * 24 * 3600 - 1))

    # duración en segundos: 3 min a 60 min, con sesgo a trayectos cortos
    dur = int(max(180, min(3600, random.gauss(900, 450))))
    dropoff = pickup + timedelta(seconds=dur)

    # distancia (millas): correlacionada con duración, con ruido
    miles = max(0.1, (dur / 300.0) + random.uniform(-0.5, 0.8))
    miles = round(miles, 3)

    # tarifa: base + componente por milla + componente por minuto (muy simplificado)
    fare = 2.5 + (miles * 1.8) + ((dur / 60.0) * 0.35)
    fare = round(max(3.0, fare), 2)

    # campos adicionales (opcionales) similares a TLC
    rows.append({
        "hvfhs_license_num": random.choice(["HV0002", "HV0003", "HV0005"]),
        "dispatching_base_num": random.choice(["B00001", "B00002", "B00003", "B00004"]),
        "pickup_datetime": pickup,
        "dropoff_datetime": dropoff,
        "PULocationID": pu,
        "DOLocationID": do,
        "trip_miles": miles,
        "trip_time_sec": dur,
        "fare_amount": fare
    })

df = pd.DataFrame(rows)

# Esquema explícito para consistencia
schema = pa.schema([
    ("hvfhs_license_num", pa.string()),
    ("dispatching_base_num", pa.string()),
    ("pickup_datetime", pa.timestamp("ms")),
    ("dropoff_datetime", pa.timestamp("ms")),
    ("PULocationID", pa.int32()),
    ("DOLocationID", pa.int32()),
    ("trip_miles", pa.float64()),
    ("trip_time_sec", pa.int32()),
    ("fare_amount", pa.float64()),
])

table = pa.Table.from_pandas(df, schema=schema, preserve_index=False)

os.makedirs(os.path.dirname(OUT_PATH), exist_ok=True)
pq.write_table(table, OUT_PATH, compression="snappy")

print(f"OK: generado {OUT_PATH} con {N} filas")
