# NYC vs Tokyo — Subway Accessibility & Density

A compact, reproducible project comparing **New York City** and **Tokyo** subway systems using open data.  
I ingest raw transit data, transform it with **DuckDB SQL**, and publish a **Power BI** report with clear KPIs: station counts, line counts, transfer hubs, station spacing, and “walk to nearest station” accessibility.

---

## Highlights (What I did / skills demonstrated)

- **Open data acquisition**
  - NYC: MTA **Static GTFS** (Regular Subway feed) → `stops.txt`, `routes.txt`
  - Tokyo: **OpenStreetMap** via **Overpass** exports → `tokyo_subway_stations_osm.csv`, `tokyo_subway_lines_osm.csv`
- **Data engineering with SQL (DuckDB)**
  - Built reproducible pipelines (no paid infra) and materialized **mart** tables
  - Station deduping (platform → station) using `parent_station`, geospatial aggregations, window functions
  - Haversine distance calcs (nearest & 5th-nearest neighbors), grid-sampling model for walk access
- **Analytical modeling**
  - KPIs: station/line counts, transfer hubs (spatial clustering), spacing distributions, walk accessibility (avg/median/P90, % within 800m)
- **Visualization & communication**
  - Power BI report with executive overview, maps (optional), histograms, stacked bands, and clear methods page
  - Professional data citations, assumptions, and limitations

---

## Data Sources

- **Metropolitan Transportation Authority (MTA).** (2025). *Static GTFS data — Subway (Regular feed)*. Files used: `stops.txt`, `routes.txt`. Retrieved Oct 5–7, 2025. https://www.mta.info/developers  
- **OpenStreetMap contributors.** (2025). *OpenStreetMap database*. Retrieved via Overpass API (query selecting `railway=station` AND `station=subway` within Tokyo administrative boundary). Exports: `tokyo_subway_stations_osm.csv`, `tokyo_subway_lines_osm.csv`. Retrieved Oct 5–7, 2025. https://www.openstreetmap.org • https://overpass-turbo.eu

**Licenses/Attribution:**  
“© OpenStreetMap contributors, **ODbL**.”  
“MTA GTFS data used under MTA developer terms; this work is **not endorsed** by the MTA.”