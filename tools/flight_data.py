"""Build FlightData.lua: flight leg lengths and measured flight times, for the flight timer.

Usage: python tools/flight_data.py [--build 1.60.1.71309] [--inflight <commit>]

Leg lengths: the TaxiNodes, TaxiPath and TaxiPathNode client tables of a WoW Forever
build (wago.tools product wowf, the live game; the newest listed 1.60.x build unless
--build names one, which may also be a beta build), as CSV from wago.tools. A leg is
a TaxiPath between two different flight masters on one continent; its length is the
sum of the straight lines between its points, in yards. Transport loops, quest paths
and retired nodes are left out. A node flagged for neither faction counts for both.

Flight times: InFlight's (MIT, github.com/LudiusMaximus/InFlight; the newest commit
on main unless --inflight names one), the times its users measured, from start to
end of a whole flight, in seconds without speed bonuses: its Classic Era table with
its WoW Forever table on top, as InFlight itself loads them on WoW Forever. Its node
IDs are the client's TaxiNodes IDs; a node the client does not have is left out.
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
INFLIGHT_HEAD = "https://api.github.com/repos/LudiusMaximus/InFlight/commits/main"
INFLIGHT_FILE = "https://raw.githubusercontent.com/LudiusMaximus/InFlight/{}/Defaults.lua"
FAMILY = re.compile(r"^1\.6\d\.\d+\.\d+$")
SKIP = re.compile(r"^(Transport|Quest Path|Generic|zzOLD)")
SIDES = (("Alliance", 1), ("Horde", 2))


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
    picked = [s for s, bit in SIDES if int(node["Flags"]) & bit]
    return picked or [s for s, _ in SIDES]


def usable(node):
    return node is not None and not SKIP.match(node["Name_lang"])


def leg_lengths(build, nodes):
    points = {}
    for p in rows("TaxiPathNode", build):
        points.setdefault(p["PathID"], []).append(p)
    legs = {s: {} for s, _ in SIDES}
    for path in rows("TaxiPath", build):
        a, b = nodes.get(path["FromTaxiNode"]), nodes.get(path["ToTaxiNode"])
        line = sorted(points.get(path["ID"], []), key=lambda p: int(p["NodeIndex"]))
        if not (usable(a) and usable(b) and line) or a["Name_lang"] == b["Name_lang"]:
            continue
        if len({p["ContinentID"] for p in line}) > 1:
            continue
        yards = round(sum(math.dist([float(p[k]) for k in ("Loc_0", "Loc_1", "Loc_2")],
                                    [float(q[k]) for k in ("Loc_0", "Loc_1", "Loc_2")])
                          for p, q in zip(line, line[1:])))
        for side in set(sides(a)) & set(sides(b)):
            known = legs[side].setdefault(a["Name_lang"], {})
            if known.get(b["Name_lang"], yards) != yards:
                sys.exit("two %s legs %s > %s differ" % (side, a["Name_lang"], b["Name_lang"]))
            known[b["Name_lang"]] = yards
    return legs


# One table literal of InFlight's Defaults.lua: side > source node ID > dest node ID = seconds.
def inflight_table(text, name):
    start = text.find("local %s = {" % name)
    if start < 0:
        sys.exit("InFlight's Defaults.lua has no " + name)
    table, depth, side, source = {}, 0, None, None
    for line in text[start:].splitlines():
        s = line.split("--")[0].strip()
        opened = re.match(r'^\["?(\w+)"?\] = \{$', s)
        timed = re.match(r'^\[(\d+)\] = (\d+),$', s)
        if opened:
            depth += 1
            if depth == 2:
                side = opened.group(1)
            elif depth == 3:
                source = int(opened.group(1)) if opened.group(1).isdigit() else None
        elif timed and depth == 3 and source is not None:
            table.setdefault(side, {}).setdefault(source, {})[int(timed.group(1))] = int(timed.group(2))
        elif s.endswith("{"):
            depth += 1
        elif s.startswith("}"):
            depth -= 1
            if depth == 0:
                return table
    sys.exit("InFlight's %s does not close" % name)


def flight_times(commit, nodes):
    text = get(INFLIGHT_FILE.format(commit))
    merged = {}
    for name in ("global_classic", "global_forever"):
        for side, sources in inflight_table(text, name).items():
            for source, dests in sources.items():
                merged.setdefault(side, {}).setdefault(source, {}).update(dests)
    times = {s: {} for s, _ in SIDES}
    for side, sources in merged.items():
        for source, dests in sources.items():
            a = nodes.get(str(source))
            for dest, seconds in dests.items():
                b = nodes.get(str(dest))
                if side in times and usable(a) and usable(b) and seconds > 0:
                    times[side].setdefault(a["Name_lang"], {})[b["Name_lang"]] = seconds
    return times


def lua_string(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def lua_sides(name, table, out):
    out.append("\t%s = {" % name)
    for side, _ in SIDES:
        out.append("\t\t%s = {" % side)
        for start in sorted(table[side]):
            out.append("\t\t\t[%s] = {" % lua_string(start))
            for end, value in sorted(table[side][start].items()):
                out.append("\t\t\t\t[%s] = %d," % (lua_string(end), value))
            out.append("\t\t\t},")
        out.append("\t\t},")
    out.append("\t},")


def option(name):
    args = sys.argv[1:]
    return args[args.index(name) + 1] if name in args and args.index(name) + 1 < len(args) else None


def main():
    build = option("--build") or newest_build()
    commit = option("--inflight") or json.loads(get(INFLIGHT_HEAD))["sha"]
    nodes = {n["ID"]: n for n in rows("TaxiNodes", build)}
    legs = leg_lengths(build, nodes)
    times = flight_times(commit, nodes)
    out = [
        "-- Flight data for Flights.lua, by side (Alliance, Horde), from and to flight master names",
        "-- (the client's English names). Do not edit; run tools/flight_data.py again.",
        "-- legs: yards along the flight path of each leg, from the WoW Forever client tables",
        "--   TaxiNodes, TaxiPath and TaxiPathNode (build %s, via wago.tools); game data, used as facts." % build,
        "-- times: seconds of a whole flight without speed bonuses, measured by InFlight's users",
        "--   (InFlight, MIT License, Copyright (c) 2009-2024 TotalPackage, 2022 Deranjata,",
        "--   2025-2026 LudiusMaximus; commit %s; full text in Licenses/InFlight-LICENSE.txt)." % commit,
        "HaploBox.FlightData = {",
    ]
    empty = ["%s %s" % (kind, side) for kind, table in (("legs", legs), ("times", times))
             for side, _ in SIDES if not table[side]]
    if empty:
        sys.exit("FlightData.lua not written: no %s (a source read may have failed)" % ", ".join(empty))
    lua_sides("legs", legs, out)
    lua_sides("times", times, out)
    out.append("}")
    OUT.write_text("\n".join(out) + "\n", encoding="utf-8", newline="\n")

    def count(table, side):
        return sum(len(v) for v in table[side].values())

    print("wrote %s: build %s, InFlight %s; legs %d Alliance, %d Horde; times %d Alliance, %d Horde" % (
        OUT.name, build, commit[:12], count(legs, "Alliance"), count(legs, "Horde"),
        count(times, "Alliance"), count(times, "Horde")))


if __name__ == "__main__":
    main()
