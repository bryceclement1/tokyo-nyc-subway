-- sql/build_subway_only.sql
INSTALL httpfs;  LOAD httpfs;

CREATE SCHEMA IF NOT EXISTS raw;
CREATE SCHEMA IF NOT EXISTS mart;

-- ---------------- NYC (GTFS) ----------------
CREATE OR REPLACE TABLE raw.nyc_stops AS
SELECT * FROM read_csv_auto('data_raw/stops.txt');

CREATE OR REPLACE TABLE mart.nyc_stations AS
SELECT DISTINCT
  COALESCE(parent_station, stop_id)                           AS station_id,
  ANY_VALUE(stop_name)                                        AS station_name,
  AVG(CAST(stop_lat AS DOUBLE))                               AS lat,
  AVG(CAST(stop_lon AS DOUBLE))                               AS lon
FROM raw.nyc_stops
WHERE COALESCE(TRY_CAST(location_type AS INTEGER), 0) IN (0,1)
GROUP BY COALESCE(parent_station, stop_id);

CREATE OR REPLACE TABLE raw.nyc_routes AS
SELECT * FROM read_csv_auto('data_raw/routes.txt');

CREATE OR REPLACE TABLE mart.nyc_lines AS
SELECT DISTINCT
  TRIM(route_id) AS route_id,
  NULLIF(TRIM(COALESCE(route_long_name, route_short_name)), '') AS line_name
FROM raw.nyc_routes;

-- ---------------- Tokyo (OSM Overpass CSVs) ----------------
-- NOTE: Your export headers are "@id", "@lat", "@lon"
CREATE OR REPLACE TABLE raw.tokyo_stations_osm AS
SELECT * FROM read_csv_auto('data_raw/tokyo_subway_stations_osm.csv');

CREATE OR REPLACE TABLE mart.tokyo_stations AS
SELECT DISTINCT
  CAST("@id" AS VARCHAR)                                      AS station_id,
  NULLIF(COALESCE("name:en", name), '')                       AS station_name,
  CAST("@lat" AS DOUBLE)                                      AS lat,
  CAST("@lon" AS DOUBLE)                                      AS lon
FROM raw.tokyo_stations_osm
WHERE COALESCE(station, 'subway') = 'subway';

CREATE OR REPLACE TABLE raw.tokyo_lines_osm AS
SELECT * FROM read_csv_auto('data_raw/tokyo_subway_lines_osm.csv');

CREATE OR REPLACE TABLE mart.tokyo_lines AS
SELECT DISTINCT
  CAST("@id" AS VARCHAR)                                      AS route_rel_id,
  NULLIF(COALESCE("name:en", name), '')                       AS line_name
FROM raw.tokyo_lines_osm
WHERE COALESCE(route, 'subway') = 'subway';

-- ---------------- Unified & KPIs ----------------
CREATE OR REPLACE TABLE mart.transit_stations AS
SELECT 'NYC' AS city, station_id, station_name, lat, lon FROM mart.nyc_stations
UNION ALL
SELECT 'Tokyo', station_id, station_name, lat, lon FROM mart.tokyo_stations;

CREATE OR REPLACE TABLE mart.transit_lines AS
SELECT 'NYC' AS city, route_id   AS line_id, line_name FROM mart.nyc_lines
UNION ALL
SELECT 'Tokyo', route_rel_id     AS line_id, line_name FROM mart.tokyo_lines;

CREATE OR REPLACE TABLE mart.kpi_station_counts AS
SELECT city, COUNT(*) AS station_count
FROM mart.transit_stations
GROUP BY city
ORDER BY city;

CREATE OR REPLACE TABLE mart.kpi_line_counts AS
SELECT city, COUNT(*) AS line_count
FROM mart.transit_lines
GROUP BY city
ORDER BY city;

-- ---------------- Exports ----------------
COPY (SELECT * FROM mart.nyc_stations)           TO 'marts/nyc_stations.csv'          (HEADER, DELIMITER ',');
COPY (SELECT * FROM mart.tokyo_stations)         TO 'marts/tokyo_stations.csv'        (HEADER, DELIMITER ',');
COPY (SELECT * FROM mart.nyc_lines)              TO 'marts/nyc_lines.csv'             (HEADER, DELIMITER ',');
COPY (SELECT * FROM mart.tokyo_lines)            TO 'marts/tokyo_lines.csv'           (HEADER, DELIMITER ',');
COPY (SELECT * FROM mart.kpi_station_counts)     TO 'marts/kpi_station_counts.csv'    (HEADER, DELIMITER ',');
COPY (SELECT * FROM mart.kpi_line_counts)        TO 'marts/kpi_line_counts.csv'       (HEADER, DELIMITER ',');
