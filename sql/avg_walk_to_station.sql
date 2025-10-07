-- Estimate average straight-line walk distance to nearest subway station.
-- Produces:
--   marts/kpi_walk_to_station_summary.csv
--   marts/kpi_walk_to_station_grid.csv

-- ===== Summary table =====
CREATE OR REPLACE TABLE mart.kpi_walk_to_station_summary AS
WITH params AS (
  SELECT
    0.003::DOUBLE AS cell_deg,  -- grid step (~0.003° ≈ 333 m). Smaller = finer, slower.
    5.0::DOUBLE   AS max_km,    -- drop ocean/void cells farther than this from any station
    0.8::DOUBLE   AS near_km    -- “within 800 m” KPI
),
extents AS (
  SELECT city,
         MIN(lat) AS min_lat, MAX(lat) AS max_lat,
         MIN(lon) AS min_lon, MAX(lon) AS max_lon
  FROM mart.transit_stations
  GROUP BY city
),
grid AS (
  SELECT
    e.city,
    (e.min_lat - 3*p.cell_deg) + i_lat.i * p.cell_deg AS lat,
    (e.min_lon - 3*p.cell_deg) + i_lon.i * p.cell_deg AS lon
  FROM extents e
  JOIN params p ON TRUE
  JOIN LATERAL (
    SELECT
      CAST(CEIL(((e.max_lat - e.min_lat) + 6*p.cell_deg) / p.cell_deg) AS BIGINT) AS n_lat,
      CAST(CEIL(((e.max_lon - e.min_lon) + 6*p.cell_deg) / p.cell_deg) AS BIGINT) AS n_lon
  ) dims ON TRUE
  JOIN LATERAL range(0, dims.n_lat) AS i_lat(i) ON TRUE
  JOIN LATERAL range(0, dims.n_lon) AS i_lon(i) ON TRUE
),
nearest AS (
  SELECT
    g.city, g.lat, g.lon,
    MIN(
      2*6371.0 * ASIN(
        SQRT(
          POWER(SIN(RADIANS((s.lat - g.lat)/2)),2) +
          COS(RADIANS(g.lat))*COS(RADIANS(s.lat))*
          POWER(SIN(RADIANS((s.lon - g.lon)/2)),2)
        )
      )
    ) AS dist_km
  FROM grid g
  JOIN mart.transit_stations s
    ON s.city = g.city
  GROUP BY g.city, g.lat, g.lon
),
sample AS (
  SELECT n.*
  FROM nearest n
  JOIN params p ON TRUE
  WHERE n.dist_km <= p.max_km
),
summary AS (
  SELECT
    city,
    AVG(dist_km)*1000                AS avg_walk_m,
    MEDIAN(dist_km)*1000             AS p50_walk_m,
    QUANTILE_CONT(dist_km, 0.9)*1000 AS p90_walk_m,
    AVG(CASE WHEN dist_km <= (SELECT near_km FROM params) THEN 1 ELSE 0 END)*100
      AS pct_within_800m
  FROM sample
  GROUP BY city
)
SELECT * FROM summary;

-- ===== Grid table for mapping =====
CREATE OR REPLACE TABLE mart.kpi_walk_to_station_grid AS
WITH params AS (
  SELECT
    0.003::DOUBLE AS cell_deg,
    5.0::DOUBLE   AS max_km
),
extents AS (
  SELECT city,
         MIN(lat) AS min_lat, MAX(lat) AS max_lat,
         MIN(lon) AS min_lon, MAX(lon) AS max_lon
  FROM mart.transit_stations
  GROUP BY city
),
grid AS (
  SELECT
    e.city,
    (e.min_lat - 3*p.cell_deg) + i_lat.i * p.cell_deg AS lat,
    (e.min_lon - 3*p.cell_deg) + i_lon.i * p.cell_deg AS lon
  FROM extents e
  JOIN params p ON TRUE
  JOIN LATERAL (
    SELECT
      CAST(CEIL(((e.max_lat - e.min_lat) + 6*p.cell_deg) / p.cell_deg) AS BIGINT) AS n_lat,
      CAST(CEIL(((e.max_lon - e.min_lon) + 6*p.cell_deg) / p.cell_deg) AS BIGINT) AS n_lon
  ) dims ON TRUE
  JOIN LATERAL range(0, dims.n_lat) AS i_lat(i) ON TRUE
  JOIN LATERAL range(0, dims.n_lon) AS i_lon(i) ON TRUE
),
nearest AS (
  SELECT
    g.city, g.lat, g.lon,
    MIN(
      2*6371.0 * ASIN(
        SQRT(
          POWER(SIN(RADIANS((s.lat - g.lat)/2)),2) +
          COS(RADIANS(g.lat))*COS(RADIANS(s.lat))*
          POWER(SIN(RADIANS((s.lon - g.lon)/2)),2)
        )
      )
    ) AS dist_km
  FROM grid g
  JOIN mart.transit_stations s
    ON s.city = g.city
  GROUP BY g.city, g.lat, g.lon
)
SELECT city, lat, lon, dist_km*1000 AS dist_m
FROM nearest
WHERE dist_km <= (SELECT max_km FROM params);

-- ===== Exports =====
COPY (SELECT * FROM mart.kpi_walk_to_station_summary)
TO 'marts/kpi_walk_to_station_summary.csv' (HEADER, DELIMITER ',');

COPY (SELECT * FROM mart.kpi_walk_to_station_grid)
TO 'marts/kpi_walk_to_station_grid.csv' (HEADER, DELIMITER ',');
