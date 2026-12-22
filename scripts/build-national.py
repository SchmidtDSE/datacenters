#!/usr/bin/env python3
"""Write the report's national baseline: explorer/config/themes/<t>/<t>-national.sql.

The map app's report has a United States view beside the data centers. Its rows for each pillar
are the typical US value of each variable, from a fixed sample of about 2,000 res-8 cells in the
contiguous US (the us-sample branch of explorer/sql/units.sql), scored with the same pillar SQL
as the facilities:

  value  Composition variables (social vulnerability, people of colour, poverty, income) are
         weighted by the residents around each sample cell, so they describe the typical US
         resident; the regulatory screen's distances, capped at the radius, are a median over
         cells; the rest are a plain mean over cells, so they describe a typical place.
         Facility attributes and the watershed count have no national value.

The value depends only on the radius. GLEN places it among the facilities in view, so the
report shows where a typical US location would rank among them; this script writes no
percentiles. The facility card's national row is live SQL (explorer/sql/national/facility.sql).

Sample results are cached in explorer/data/national/, which git ignores; pass --refresh to
query them again after changing a pillar's SQL.

  python3 scripts/build-national.py [--refresh]
"""
import json
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "explorer"
MCP = "https://datacenters.nrp-nautilus.io/api/mcp"
PILLARS = ["justice", "climate", "water", "biodiversity", "regulatory"]
RADII = [1, 3, 5]
RESIDENT_WEIGHTED = {"svi", "people_of_colour", "poverty", "income"}
NO_BASELINE = {"watershed_peers"}  # counts other sample cells, which means nothing
# distances capped at the radius: most sample cells sit at the cap, so a mean understates the
# typical distance; use the median
MEDIAN = {"critical_habitat_mi", "proposed_habitat_mi", "wetland_mi", "floodplain_mi", "river_mi", "tribal_mi"}


def query(sql):
    wrapped = f"SELECT CAST(to_json(list(__q)) AS VARCHAR) AS __json FROM (\n{sql.strip().rstrip(';')}\n) __q"
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/call",
                       "params": {"name": "query", "arguments": {"sql_query": wrapped}}}).encode()
    req = urllib.request.Request(MCP, data=body, headers={
        "Content-Type": "application/json", "Accept": "application/json, text/event-stream"})
    text = urllib.request.urlopen(req, timeout=900).read().decode()
    for line in text.splitlines():
        if line.startswith("data:"):
            text = line[5:]
    msg = json.loads(text)
    if "error" in msg:
        raise RuntimeError(msg["error"])
    out = "".join(c.get("text", "") for c in msg["result"]["content"])
    a, b = out.find("["), out.rfind("]")
    if a < 0 or b < a:
        raise RuntimeError(out[:500])
    return json.loads(out[a:b + 1])


def sample_rows(theme, radius, refresh):
    """The theme's rows for every sample cell at one radius, cached in data/national/."""
    cache = ROOT / "data" / "national" / f"{theme}-radius-{radius}.json"
    if cache.exists() and not refresh:
        return json.loads(cache.read_text())
    sql = (ROOT / "config" / "themes" / theme / f"{theme}-all.sql").read_text()
    for k, v in {"SOURCE": "us-sample", "STATUS": "'all'", "GROWTH": "moderate", "RADIUS": str(radius)}.items():
        sql = sql.replace("{{" + k + "}}", v)
    rows = query(sql)
    cache.parent.mkdir(parents=True, exist_ok=True)
    cache.write_text(json.dumps(rows))
    print(f"sample {theme} radius {radius}: {len({r['id'] for r in rows})} cells")
    return rows


def baselines(radius, refresh):
    """{theme: {variable: row with the national value}} at one radius."""
    residents = {r["id"]: r["value"] or 0 for r in sample_rows("justice", radius, refresh) if r["variable"] == "residents"}
    out = {}
    for theme in PILLARS:
        by_var = {}
        for r in sample_rows(theme, radius, refresh):
            by_var.setdefault(r["variable"], []).append(r)
        out[theme] = {}
        for var, rows in by_var.items():
            vals = [(r["value"], residents.get(r["id"], 0) if var in RESIDENT_WEIGHTED else 1)
                    for r in rows if r["value"] is not None]
            w = sum(x for _, x in vals)
            if var in NO_BASELINE or not vals or w == 0:
                value = None
            elif var in MEDIAN:
                xs = sorted(v for v, _ in vals)
                value = (xs[(len(xs) - 1) // 2] + xs[len(xs) // 2]) / 2
            else:
                value = sum(v * x for v, x in vals) / w
            meta = {k: rows[0][k] for k in ("variable", "label", "unit", "fmt", "scale", "dir")}
            out[theme][var] = {**meta, "value": value}
    return out


def lit(v):
    if v is None:
        return "NULL"
    if isinstance(v, str):
        return "'" + v.replace("'", "''") + "'"
    return repr(v)


def main():
    refresh = "--refresh" in sys.argv
    national = {r: baselines(r, refresh) for r in RADII}
    for theme in PILLARS:
        rows = [f"({r}, " + ", ".join(lit(b[k]) for k in ("variable", "label", "value", "unit", "fmt", "scale", "dir")) + ")"
                for r in RADII for b in sorted(national[r][theme].values(), key=lambda b: b["variable"])]
        out = ROOT / "config" / "themes" / theme / f"{theme}-national.sql"
        out.write_text(
            "-- Generated by scripts/build-national.py: the typical US value of each variable at each radius,\n"
            "-- from a fixed sample of US locations scored with the same SQL as the facilities.\n"
            "SELECT variable, label, CAST(value AS DOUBLE) AS value, unit, fmt, scale, dir\n"
            "FROM (VALUES\n  " + ",\n  ".join(rows) + "\n) v(radius, variable, label, value, unit, fmt, scale, dir)\n"
            "WHERE radius = {{RADIUS}}\nORDER BY variable\n")
        print(out)


if __name__ == "__main__":
    main()
