-- The facility card for the United States: the facilities in view, counted and summed, as
-- the explorer's national view reported them. scripts/build-explorer-sql.py puts the facility
-- query (one row per facility in view) in front of this as facility_rows.
SELECT 'United States' AS name,
       ANY_VALUE(source) AS source,
       format('{:,} facilities in view', COUNT(*)) AS status,
       CASE WHEN COUNT(DISTINCT operator) > 0 THEN format('{:,} named operators', COUNT(DISTINCT operator)) END AS operator,
       NULL AS tenant,
       SUM(mw) AS mw,
       CASE WHEN COUNT(year) > 0 THEN format('{:,} facilities give a year, {} to {}', COUNT(year), MIN(year), MAX(year)) END AS online,
       CASE WHEN COUNT(power_source) = 0 THEN NULL
            WHEN ANY_VALUE(source) = 'Epoch AI' THEN format('{:,} name a power supplier', COUNT(power_source))
            ELSE format('{:,} of {:,} reporting name natural gas', COUNT(*) FILTER (WHERE lower(power_source) LIKE '%gas%'), COUNT(power_source)) END AS power_source,
       NULL AS dedicated_power,
       CASE WHEN COUNT(cooling) > 0 THEN format('{:,} of {:,} reporting use water cooling',
            COUNT(*) FILTER (WHERE lower(cooling) LIKE 'water%' OR lower(cooling) LIKE '100\%%' ESCAPE '\'), COUNT(cooling)) END AS cooling,
       CASE WHEN ANY_VALUE(source) = 'FracTracker' THEN format('{:,} facilities with community pushback reported',
            COUNT(*) FILTER (WHERE lower(pushback) = 'yes')) END AS pushback,
       NULL AS resistance,
       CASE WHEN COUNT(nda) > 0 THEN format('{:,} facilities report an NDA', COUNT(*) FILTER (WHERE lower(nda) LIKE 'yes%')) END AS nda,
       NULL AS state,
       format('{:,} counties in {} states', COUNT(DISTINCT COALESCE(state, '') || '|' || COALESCE(county, '')), COUNT(DISTINCT COALESCE(state, ''))) AS county,
       format('{:,} facilities in places with a local action', COUNT(*) FILTER (WHERE actions <> 'None recorded')) AS actions,
       format('{:,} facilities with another source within 1.5 km', COUNT(*) FILTER (WHERE nearby <> 'None')) AS nearby
FROM (SELECT *, TRY_CAST(regexp_extract(online, '20\d\d') AS INTEGER) AS year FROM facility_rows)
