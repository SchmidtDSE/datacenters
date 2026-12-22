-- The chosen data center's cells: the res-8 cells whose centre lies within {{RADIUS}} miles of
-- its point ({{LAT}}, {{LON}} from list.sql), as units.sql's ring. The report's queries rank
-- every facility and do not read these; the map's radius layer and the chat's cells token do.
SELECT DISTINCT h3_cell_to_parent(h8, 0)::BIGINT AS h0, h8
FROM (
  SELECT UNNEST(h3_grid_disk(h3_latlng_to_cell({{LAT}}, {{LON}}, 8),
                             CAST(CEIL({{RADIUS}} * 1.609344 / 0.69) AS INTEGER) + 1))::UBIGINT AS h8
)
WHERE 2 * 6371.0088 * ASIN(SQRT(
        POWER(SIN(RADIANS(h3_cell_to_lat(h8) - {{LAT}}) / 2), 2)
        + COS(RADIANS({{LAT}})) * COS(RADIANS(h3_cell_to_lat(h8)))
          * POWER(SIN(RADIANS(h3_cell_to_lng(h8) - {{LON}}) / 2), 2)))
      <= {{RADIUS}} * 1.609344
