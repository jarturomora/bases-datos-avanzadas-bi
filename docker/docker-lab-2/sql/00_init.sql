ALTER SYSTEM SET max_parallel_workers = 16;
ALTER SYSTEM SET max_parallel_workers_per_gather = 8;
ALTER SYSTEM SET shared_buffers = '512MB';
ALTER SYSTEM SET work_mem = '64MB';
SELECT pg_reload_conf();

CREATE SCHEMA IF NOT EXISTS cma;

-- Tablespaces (ya con permisos corregidos desde script)
CREATE TABLESPACE ts_fhv_1 LOCATION '/tablespaces/ts1';
CREATE TABLESPACE ts_fhv_2 LOCATION '/tablespaces/ts2';
CREATE TABLESPACE ts_fhv_3 LOCATION '/tablespaces/ts3';

DROP TABLE IF EXISTS cma.fhv_trips CASCADE;

CREATE TABLE cma.fhv_trips (
  trip_id BIGSERIAL,
  hvfhs_license_num TEXT,
  dispatching_base_num TEXT,
  pickup_datetime TIMESTAMP,
  dropoff_datetime TIMESTAMP,
  pulocationid INT,
  dolocationid INT,
  trip_miles NUMERIC,
  trip_time_sec INT,
  fare_amount NUMERIC,
  PRIMARY KEY (trip_id, pulocationid)
) PARTITION BY RANGE (pulocationid);

CREATE TABLE cma.fhv_trips_p1 PARTITION OF cma.fhv_trips
FOR VALUES FROM (1) TO (100) TABLESPACE ts_fhv_1;

CREATE TABLE cma.fhv_trips_p2 PARTITION OF cma.fhv_trips
FOR VALUES FROM (100) TO (200) TABLESPACE ts_fhv_2;

CREATE TABLE cma.fhv_trips_p3 PARTITION OF cma.fhv_trips
FOR VALUES FROM (200) TO (1000000) TABLESPACE ts_fhv_3;

CREATE INDEX ON cma.fhv_trips_p1 (pulocationid, pickup_datetime);
CREATE INDEX ON cma.fhv_trips_p2 (pulocationid, pickup_datetime);
CREATE INDEX ON cma.fhv_trips_p3 (pulocationid, pickup_datetime);
