"""Build FlightData.lua: the length of every flight leg, for the flight timer.

Usage: python tools/flight_data.py [--build 1.60.1.71091]

Reads the TaxiNodes, TaxiPath and TaxiPathNode client tables of a WoW Forever
build (wago.tools product wowf, the live game; the newest listed 1.60.x build
unless --build names one, which may also be a beta build) as CSV from wago.tools, and writes FlightData.lua next
to the addon's other files. A leg is a TaxiPath between two different flight
masters on one continent; its length is the sum of the straight lines between
its points, in yards. Transport loops, quest paths and retired nodes are left out.
A node flagged for neither faction counts for both.
"""
import csv
import io
import json
import math
import pathlib
import re
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "FlightData.lua"
BUILDS = "https://wago.tools/api/builds"
TABLE = "https://wago.tools/db2/{}/csv?build={}"
FAMILY = re.compile(r"^1\.6\d\.\d+\.\d+$")
SKIP = re.compile(r"^(Transport|Quest Path|Generic|zzOLD)")
ALLIANCE, HORDE = 1, 2


def get(url):
    req = urllib.request.Request(url, headers={"User-Agent": "haplobox-flight-data"})
    with urllib.request.urlopen(req, timeout=60) as res:
        return res.read().decode("utf-8")


def newest_build():
    listed = [b.get("version", "") for b in json.loads(get(BUILDS)).get("wowf", [])]
    builds = [v for v in listed if FAMILY.match(v)]
    if not builds:
        sys.exit("no WoW Forever (1.60.x) build listed on wago.tools")
    return max(builds, key=lambda v: [int(p) for p in v.split(".")])


def rows(name, build):
    return list(csv.DictReader(io.StringIO(get(TABLE.format(name, build)))))


def sides(node):
    flags = int(node["Flags"])
    picked = [s for s, bit in (("Alliance", ALLIANCE), ("Horde", HORDE)) if flags & bit]
    return picked or ["Alliance", "Horde"]


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    build = sys.argv[2] if len(sys.argv) > 2 and sys.argv[1] == "--build" else newest_build()
    nodes = {n["ID"]: n for n in rows("TaxiNodes", build)}
    points = {}
    for p in rows("TaxiPathNode", build):
        points.setdefault(p["PathID"], []).append(p)
    legs = {"Alliance": {}, "Horde": {}}
    for path in rows("TaxiPath", build):
        a, b = nodes.get(path["FromTaxiNode"]), nodes.get(path["ToTaxiNode"])
        line = sorted(points.get(path["ID"], []), key=lambda p: int(p["NodeIndex"]))
        if not (a and b and line) or SKIP.match(a["Name_lang"]) or SKIP.match(b["Name_lang"]):
            continue
        if a["Name_lang"] == b["Name_lang"] or len({p["ContinentID"] for p in line}) > 1:
            continue
        yards = round(sum(math.dist([float(p[k]) for k in ("Loc_0", "Loc_1", "Loc_2")],
                                    [float(q[k]) for k in ("Loc_0", "Loc_1", "Loc_2")])
                          for p, q in zip(line, line[1:])))
        for side in set(sides(a)) & set(sides(b)):
            known = legs[side].setdefault(a["Name_lang"], {})
            if known.get(b["Name_lang"], yards) != yards:
                sys.exit("two %s legs %s > %s differ" % (side, a["Name_lang"], b["Name_lang"]))
            known[b["Name_lang"]] = yards
    out = [
        "-- Flight legs for Flights.lua: [side][from][to] = yards along the flight path.",
        "-- Built by tools/flight_data.py from the WoW Forever client tables TaxiNodes, TaxiPath",
        "-- and TaxiPathNode (build %s, via wago.tools); game data, used as facts." % build,
        "-- Names are the client's English flight master names. Do not edit; run the tool again.",
        "HaploBox.FlightData = {",
    ]
    for side in ("Alliance", "Horde"):
        out.append("\t%s = {" % side)
        for start in sorted(legs[side]):
            out.append("\t\t[%s] = {" % lua_string(start))
            for end, yards in sorted(legs[side][start].items()):
                out.append("\t\t\t[%s] = %d," % (lua_string(end), yards))
            out.append("\t\t},")
        out.append("\t},")
    out.append("}")
    OUT.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")
    print("wrote %s: build %s, %d Alliance and %d Horde legs" % (
        OUT.name, build, *(sum(len(v) for v in legs[s].values()) for s in ("Alliance", "Horde"))))


main()
