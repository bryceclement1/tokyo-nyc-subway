-- sql/station_spacing.sql
-- Nearest and 5th-nearest neighbor distances per station + city summaries
-- Outputs:
--   marts/kpi_station_spacing.csv
--   marts/kpi_station_spacing_summary.csv

-- Per-station distances (nearest & 5th-nearest)
CREATE OR REPLACE TABLE mart.kpi_station_spacing AS
WITH s AS (
  SELECT city, station_id, station_name, lat, lon
  FROM mart.transit_stations
),
pairs AS (
  SELECT
    a.city, a.station_id, a.station_name,
    b.station_id AS nbr_id,
    2*6371000*ASIN(
      SQRT(
        POWER(SIN(RADIANS((b.lat - a.lat)/2)),2) +
        COS(RADIANS(a.lat))*COS(RADIANS(b.lat))*
        POWER(SIN(RADIANS((b.lon - a.lon)/2)),2)
      )
    ) AS dist_m
  FROM s a
  JOIN s b ON a.city = b.city AND a.station_id <> b.station_id
),
ranked AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY city, station_id ORDER BY dist_m ASC) AS nbr_rank
  FROM pairs
),
k AS (
  SELECT city, station_id, station_name,
         MAX(CASE WHEN nbr_rank = 1 THEN dist_m END) AS nearest_m,
         MAX(CASE WHEN nbr_rank = 5 THEN dist_m END) AS fifth_nearest_m
  FROM ranked
  WHERE nbr_rank IN (1,5)
  GROUP BY 1,2,3
)
SELECT * FROM k;

-- City-level summary
CREATE OR REPLACE TABLE mart.kpi_station_spacing_summary AS
SELECT city,
       AVG(nearest_m)                        AS avg_nearest_m,
       MEDIAN(nearest_m)                     AS p50_nearest_m,
       QUANTILE_CONT(nearest_m, 0.9)         AS p90_nearest_m,
       AVG(fifth_nearest_m)                  AS avg_5th_m
FROM mart.kpi_station_spacing
GROUP BY city;

-- Exports
COPY (SELECT * FROM mart.kpi_station_spacing)
TO 'marts/kpi_station_spacing.csv' (HEADER, DELIMITER ',');

COPY (SELECT * FROM mart.kpi_station_spacing_summary)
TO 'marts/kpi_station_spacing_summary.csv' (HEADER, DELIMITER ',');
