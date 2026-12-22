# Data Center Explorer

The Data Center Explorer ranks US data centers by their potential impacts in four pillars: environmental justice, climate footprint, water, and biodiversity and land. A fifth, the regulatory screen, measures how close each facility is to resources that trigger federal environmental review; it starts with no weight in the overall score because its wetlands, floodplains and critical habitat also feed other pillars. It is the report in the map app at https://datacenters.nrp-nautilus.io: the Explore tab shows one facility's pillars, and the Leaderboard tab ranks every facility in view. It has no JavaScript of its own: the report is configuration on [GLEN](https://github.com/SchmidtDSE/glen) v5, written by `scripts/build-layers.py` into `layers-input.json`, and the SQL in this folder. The design and the decisions behind it are in [DESIGN.md](DESIGN.md).

It was a separate [glen-charts](https://github.com/SchmidtDSE/glen-charts) page at `/explorer/` until glen-charts was deprecated in December 2026. That address now forwards to the map app.

All scores are provisional. They describe each facility's setting and what its source reports about it, not measured impacts, and the variables and weights have not been reviewed.

## Layout

| Path | Contents |
|---|---|
| `sql/units.sql` | the facilities of the chosen source and their H3 cells, shared by every query |
| `sql/themes/<t>.sql`, `sql/score.sql` | each pillar's variables, and the shared percentile ranking |
| `sql/overview/facility.sql` | the facility card |
| `sql/national/facility.sql` | the facility card for the United States: the facilities in view, counted and summed |
| `sql/list.sql`, `sql/cells.sql` | the list of data centers the reader chooses from, and the chosen one's cells |
| `config/themes/<t>/section.json` | each pillar's cards and method text, read by the map app |
| `config/themes/<t>/<t>-all.sql` | generated queries: edit `sql/`, not these |
| `config/themes/<t>/<t>-national.sql` | the United States baseline, written by `scripts/build-national.py` |
| `config/list.sql`, `config/cells.sql` | generated from `sql/` |
| `data/results/` | the rows the scoring review in `review/` read; the app does not read them |
| `review/` | the scoring review of the variables and pillars |

## How it works

The reader chooses a source, and for FracTracker a status and for PNNL projected a growth scenario, under Settings, with the radius. Every pillar query returns one row per facility in view and variable, so the report runs each once and a new facility re-runs nothing; a change of setting re-runs them. The pillars' percentiles are computed in the query among the facilities in view, and the Leaderboard recomputes them with the reader's weights.

The list of data centers holds every source, since GLEN reads it once. A facility's id is its `_cng_fid` plus a base per source (FracTracker 0, Epoch AI 1000000, PNNL atlas 2000000, PNNL projected 3000000), so the four sources' ids do not collide.

United States is the report's region. Its pillar rows are the national baseline: the typical US value of each variable, from a fixed sample of about 2,000 US locations scored with the same SQL as the facilities. GLEN places each value among the facilities in view, and the Leaderboard shows the rank a typical US location would take among them.

## Building the queries

The queries run on the app's MCP server, which reads the catalog on NRP.

```bash
# 1. write the pillar queries, the facility card, the list and the cells into config/
python3 scripts/build-explorer-sql.py

# 2. the national baseline, from a fixed sample of US locations scored with the same SQL
python3 scripts/build-national.py

# 3. the report's configuration in layers-input.json
python3 scripts/build-layers.py
```

`build-national.py` caches the sample's results in `data/national/`, which git ignores; pass `--refresh` after changing a pillar's SQL.
