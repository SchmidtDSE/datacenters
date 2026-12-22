-- The map app's list of data centers: every facility of every source, with the id the
-- queries give it (its _cng_fid plus the source's base, as in units.sql), its name, the box
-- the map fits to, and its point, which cells.sql reads as {{LAT}} and {{LON}}. The list is
-- read once, so it holds every status and growth scenario; the pillars rank only the
-- facilities in view, chosen under Source, Status and Growth scenario.
WITH fac AS (
  SELECT _cng_fid AS id, facility_name AS name, 'FracTracker' AS src, lat, long AS lon
  FROM read_parquet('s3://public-datacenters/fractracker/data-centers.parquet')
  WHERE lat IS NOT NULL AND long IS NOT NULL
  UNION ALL
  SELECT 1000000 + _cng_fid, name, 'Epoch AI', latitude, longitude
  FROM read_parquet('s3://public-datacenters/epoch/ai-data-centers.parquet')
  WHERE country = 'United States' AND latitude IS NOT NULL
  UNION ALL
  SELECT 2000000 + _cng_fid, COALESCE(NULLIF(name, ''), NULLIF(operator, ''), 'Campus ' || id), 'PNNL atlas', lat, lon
  FROM read_parquet('s3://public-datacenters/pnnl-im3/atlas-campus.parquet')
  UNION ALL
  SELECT 3000000 + _cng_fid, 'Modelled site ' || id || ', ' || growth_scenario || ' growth', 'PNNL projected',
         ST_Y(ST_Centroid(geom)), ST_X(ST_Centroid(geom))
  FROM read_parquet('s3://public-datacenters/pnnl-im3/projected.parquet')
  WHERE market_gravity_weight = 50
),
cell AS (SELECT *, h3_latlng_to_cell(lat, lon, 8)::UBIGINT AS h8 FROM fac)
SELECT f.id, ANY_VALUE(f.name) || ' (' || COALESCE(ANY_VALUE(st.STUSPS) || ', ', '') || ANY_VALUE(f.src) || ')' AS name,
       ANY_VALUE(f.lon) - 0.06 AS xmin, ANY_VALUE(f.lat) - 0.045 AS ymin,
       ANY_VALUE(f.lon) + 0.06 AS xmax, ANY_VALUE(f.lat) + 0.045 AS ymax,
       ANY_VALUE(f.lat) AS lat, ANY_VALUE(f.lon) AS lon
FROM cell f
LEFT JOIN read_parquet('s3://public-census/census-2024/state/hex/h0=*/data_0.parquet') st
  ON st.h0 = h3_cell_to_parent(f.h8, 0)::BIGINT AND st.h8 = f.h8
GROUP BY f.id
ORDER BY name
