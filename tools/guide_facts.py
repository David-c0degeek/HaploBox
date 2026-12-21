"""Build GuideFacts.lua: HaploBox's own quest, NPC, object and item facts for WoW Forever.

Usage: python tools/guide_facts.py --eglink <clone> --fqdb <clone>

Sources, each read as bytes from a pinned commit (git show), so local edits or untracked
files in a clone never reach the output:
- EG Link output (github.com/JIVESCORP/eg-link-output-wowf, CC BY 4.0, credit line in the
  header of the output): players' recordings, one folder per client build. Per record and
  field the newest build that has the field wins; a field a record lacks is not a value.
- ForeverQuestDB (github.com/Sempson/ForeverQuestDB, CC0): its agreed data/ only.
- The client table ChrRaces (wago.tools, as tools/flight_data.py reads client tables), for
  the race bit of each race (PlayableRaceBit) that a quest's race mask uses.

Only facts are kept: IDs, numbers, flags, positions and the names of NPCs and objects. Quest
titles and texts are never shipped. A field is written only when a source states it, so a
missing field means "not known". Observations stay observations: the quests every seen
character had done before ("before"), the sides whose scans got or missed a quest ("seen",
"unseen"), who turned it in and the XP it paid at a level ("doneBy", "xp") and where its
objectives went up or it completed ("places", "completedAt") are counts and lists, never
rules. Objectives are kept as stated, with their kind only when EG Link names it.

Writes GuideFacts.lua (values) and tools/guide_facts_provenance.json: the build each field
came from, per kind how many records know or lack each field, the records read per input,
the values an older build stated differently (conflicts) and what was dropped.
"""
import json
import pathlib
import subprocess
import sys

from flight_data import rows

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "GuideFacts.lua"
PROVENANCE = ROOT / "tools" / "guide_facts_provenance.json"
EGLINK_PIN = "b0d2b4e293834cf6113b69d29aa71dfd959bb6da"
FQDB_PIN = "de856ea939519d6f28d5233e89a190e5f8598d44"
RACES_BUILD = "1.60.1.71542"
CELL = 0.01   # positions closer than this on one map (0-1 across it) are one place
QUEST_FIELDS = (("level", "level"), ("minLevel", "minLevel"), ("flags", "flags"), ("nextQuestId", "next"),
                ("startItemId", "startItem"))


def git(clone, *args):
    return subprocess.run(["git", "-C", str(clone), *args], check=True, capture_output=True).stdout


def pinned(clone, pin, prefix):
    """{path: bytes} of the tracked files under prefix at commit pin."""
    names = git(clone, "ls-tree", "-r", "--name-only", pin, "--", prefix).decode("utf-8").split()
    return {n: git(clone, "show", "%s:%s" % (pin, n)) for n in names}


def version(build):
    return [int(p) for p in build.split(".")]


def eglink_builds(files):
    """{build: {dataset file name: parsed JSON}} from data/wowf/<build>/<name>."""
    out = {}
    for path, data in files.items():
        parts = path.split("/")
        if len(parts) == 4 and parts[:2] == ["data", "wowf"] and parts[3].endswith(".json"):
            out.setdefault(parts[2], {})[parts[3]] = json.loads(data.decode("utf-8"))
    return out


def race_bits(table):
    """{PlayableRaceBit: race ID} for the races that have a bit."""
    return {int(r["PlayableRaceBit"]): int(r["ID"]) for r in table if int(r["PlayableRaceBit"]) >= 0}


def races(mask, bits):
    """A hex race mask as True (every race) or the sorted race IDs it allows."""
    n = int(mask, 16)
    if n == (1 << 4 * len(mask)) - 1:
        return True
    return sorted(race for bit, race in bits.items() if n >> bit & 1)


def place(p):
    """A recorded position as (uiMap, x, y) on a map the game draws, else None."""
    if not isinstance(p, dict) or not isinstance(p.get("uiMap"), int) or p["uiMap"] <= 0:
        return None
    x, y = p.get("mapX"), p.get("mapY")
    if not (isinstance(x, (int, float)) and isinstance(y, (int, float)) and 0 <= x <= 1 and 0 <= y <= 1):
        return None
    return p["uiMap"], x, y


def cluster(points):
    """Positions merged per map cell: [[uiMap, x, y]] averaged, sorted."""
    cells = {}
    for m, x, y in points:
        cells.setdefault((m, round(x / CELL), round(y / CELL)), []).append((x, y))
    return [[m, round(sum(p[0] for p in ps) / len(ps), 4), round(sum(p[1] for p in ps) / len(ps), 4)]
            for (m, _, _), ps in sorted(cells.items())]


class Facts:
    def __init__(self):
        self.kinds = {"quests": {}, "npcs": {}, "objects": {}, "items": {}}
        self.source = {}     # (kind, id) -> {field: build or [builds]}
        self.points = {}     # (kind, id, field) -> [(uiMap, x, y)]
        self.goals = {}      # (quest, index) -> (type, required, build): the newest build that observed it
        self.counts = {"conflicts": {}, "dropped": {}, "inputs": {}}

    def count(self, group, key, n=1):
        self.counts[group][key] = self.counts[group].get(key, 0) + n

    def put(self, kind, rid, key, value, build):
        """Set a field once: builds come newest first, so the first one wins; an older build
        stating another value counts as a conflict."""
        rec = self.kinds[kind].setdefault(int(rid), {})
        if key not in rec:
            rec[key] = value
            self.source.setdefault((kind, int(rid)), {})[key] = build
        elif rec[key] != value:
            self.count("conflicts", "%s.%s" % (kind, key))

    def add(self, kind, rid, key, member, build):
        """Add to a set field (givers, vendors, drop sources): every build's evidence counts."""
        rec = self.kinds[kind].setdefault(int(rid), {})
        rec.setdefault(key, set()).add(member)
        used = self.source.setdefault((kind, int(rid)), {}).setdefault(key, [])
        if build not in used:
            used.append(build)

    def seen_at(self, kind, rid, positions, build, field="points"):
        """Positions where players stood for a record; field may be (name, index) for a sub-table."""
        for p in positions or ():
            at = place(p)
            if at is None:
                self.count("dropped", "positions")
                continue
            self.points.setdefault((kind, int(rid), field), []).append(at)
            name = field if isinstance(field, str) else "%s.%s" % field
            used = self.source.setdefault((kind, int(rid)), {}).setdefault(name, [])
            if build not in used:
                used.append(build)


def objective(o):
    """A quest objective as stated: its kind when EG Link names it, and the numbers it gives."""
    out = {k: o[k] for k in ("typeId", "objectId", "amount", "storageIndex", "id") if isinstance(o.get(k), int)}
    if isinstance(o.get("type"), str):
        out["type"] = o["type"]
    return out


def present(rec, names):
    """The fields of rec that are there, so a missing one stays missing."""
    return {k: rec[k] for k in names if k in rec}


def read_eglink(facts, builds, bits):
    for build in sorted(builds, key=version, reverse=True):
        d = builds[build]
        for name, data in d.items():
            for coll, recs in data.items():
                if coll != "meta" and isinstance(recs, dict):
                    facts.count("inputs", "%s %s %s" % (build, name, coll), len(recs))
        for qid, q in d.get("quests.enUS.json", {}).get("quests", {}).items():
            for src, key in QUEST_FIELDS:
                if src in q:
                    facts.put("quests", qid, key, q[src], build)
            if "zoneAreaId" in q:
                facts.put("quests", qid, "zone", q["zoneAreaId"], build)
            elif "categoryId" in q:
                facts.put("quests", qid, "zone", -q["categoryId"], build)
            if "raceMask" in q:
                facts.put("quests", qid, "races", races(q["raceMask"], bits), build)
            if "objectives" in q:
                facts.put("quests", qid, "objectives", [objective(o) for o in q["objectives"]], build)
            if "itemDrops" in q:
                facts.put("quests", qid, "drops", sorted(i["itemId"] for i in q["itemDrops"]), build)
        scan = d.get("quest_scan.json", {})
        for qid, s in scan.get("described", {}).items():
            if "factions" in s:
                facts.put("quests", qid, "seen", s["factions"], build)
            if "noDataFactions" in s:
                facts.put("quests", qid, "unseen", s["noDataFactions"], build)
        for qid, v in scan.get("repeatable", {}).items():
            facts.put("quests", qid, "repeatable", v, build)
        for qid, v in scan.get("frequency", {}).items():
            facts.put("quests", qid, "frequency", v, build)
        for qid, p in d.get("quest_prerequisites.json", {}).get("quests", {}).items():
            facts.put("quests", qid, "before", present(p, ("before", "characters", "members")), build)
        obj = d.get("objectives.json", {})
        for qid, goals in obj.get("quests", {}).items():
            for index, g in goals.items():
                seen = (g.get("type"), g.get("required"))
                if facts.goals.setdefault((int(qid), int(index)), seen + (build,))[:2] != seen:
                    facts.count("conflicts", "quests.goal")   # an older build saw another objective there
                    continue
                facts.seen_at("quests", qid, g.get("positions"), build, ("places", int(index)))
        for qid, c in obj.get("completed", {}).items():
            facts.seen_at("quests", qid, c.get("positions"), build, "completedAt")
        for qid, done in d.get("turn_ins.json", {}).get("quests", {}).items():
            for t in done:
                for key in ("faction", "race"):
                    if isinstance(t.get(key), str):
                        facts.add("quests", qid, "doneBy", t[key], build)
                if isinstance(t.get("level"), int) and isinstance(t.get("xp"), int):
                    facts.put("quests", qid, "xp%d" % t["level"], t["xp"], build)
        npcs = d.get("npcs.json", {})
        for kind, coll in (("npcs", npcs.get("npcs", {})), ("objects", npcs.get("objects", {})),
                           ("objects", npcs.get("approached", {}))):
            for rid, r in coll.items():
                if "name" in r:
                    facts.put(kind, rid, "name", r["name"], build)
                if "side" in r:
                    facts.put(kind, rid, "side", r["side"], build)
                if r.get("interactions"):
                    facts.put(kind, rid, "services", sorted(r["interactions"]), build)
                facts.seen_at(kind, rid, r.get("positions"), build)
                for qid in r.get("offers", {}):
                    facts.add("quests", qid, "starts_" + kind, int(rid), build)
                for qid in r.get("takes", {}):
                    facts.add("quests", qid, "ends_" + kind, int(rid), build)
        for rid, r in npcs.get("hidden", {}).items():
            for qid in r.get("offers", {}):
                facts.add("quests", qid, "starts_npcs", int(rid), build)
            for qid in r.get("takes", {}):
                facts.add("quests", qid, "ends_npcs", int(rid), build)
        for cid, c in d.get("creature_details.enUS.json", {}).get("creatures", {}).items():
            if "name" in c:
                facts.put("npcs", cid, "name", c["name"], build)
        for oid, o in d.get("object_details.enUS.json", {}).get("objects", {}).items():
            if "name" in o:
                facts.put("objects", oid, "name", o["name"], build)
        for vid, v in d.get("vendors.json", {}).get("vendors", {}).items():
            for e in v.get("entries", {}).values():
                if isinstance(e.get("itemId"), int):
                    facts.add("items", e["itemId"], "vendors", int(vid), build)
        for key, s in d.get("loot.json", {}).get("sources", {}).items():
            kind, _, rid = key.split("|")[0].partition(":")
            if kind in ("npc", "object") and rid.isdigit():
                for item, i in s.get("items", {}).items():
                    if i.get("drops", 0) > 0:
                        facts.add("items", item, kind + "s", int(rid), build)


def credit(builds):
    """The attribution line every EG Link file carries in its meta (one line for all)."""
    lines = {d["meta"]["attribution"] for ds in builds.values() for d in ds.values() if "attribution" in d.get("meta", {})}
    if len(lines) != 1:
        sys.exit("EG Link files carry %d attribution lines, expected 1" % len(lines))
    return lines.pop()


def check_fqdb(files):
    """ForeverQuestDB's agreed data is read once it holds any: until then every file is empty."""
    for path, data in sorted(files.items()):
        if path.endswith(".json") and path != "data/stats.json" and json.loads(data.decode("utf-8")):
            sys.exit("ForeverQuestDB %s holds agreed data: add its reader to tools/guide_facts.py" % path)


LUA_WORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil",
             "not", "or", "repeat", "return", "then", "true", "until", "while"}


def lua_key(k):
    return k if isinstance(k, str) and k.isidentifier() and k not in LUA_WORDS else "[%s]" % lua_value(k)


def lua_value(v):
    if v is True:
        return "true"
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(v, (int, float)):
        return repr(v)
    if isinstance(v, (list, tuple, set)):
        items = sorted(v) if isinstance(v, set) else v
        return "{" + ", ".join(lua_value(i) for i in items) + "}"
    if isinstance(v, dict):
        return "{" + ", ".join("%s = %s" % (lua_key(k), lua_value(v[k])) for k in sorted(v)) + "}"
    raise TypeError(v)


GOAL_TYPES = {"monster": "monster", "item": "item", "object": "gameObject"}   # observed type -> stated type


def match_goals(facts, qid, rec):
    """An objective's index is its place in the game's objective list, known only where the goal
    players saw at that place has the stated objective's type and amount (storageIndex is not
    that place). Places are kept only for such an objective; the rest are dropped and counted."""
    places, kept = rec.get("places"), {}
    src = facts.source.setdefault(("quests", qid), {})
    for i, o in enumerate(rec.get("objectives") or [], 1):
        goal = facts.goals.get((qid, i))
        if (goal and goal[0] in GOAL_TYPES and GOAL_TYPES[goal[0]] == o.get("type")
                and isinstance(goal[1], int) and goal[1] == o.get("amount")):
            o["index"] = i
            src["objectives.%d.index" % i] = goal[2]
            if places and i in places:
                kept[i] = places[i]
    if not places:
        return
    for i in places:
        if i not in kept:
            facts.count("dropped", "places")
            src.pop("places.%d" % i, None)
    if kept:
        rec["places"] = kept
    else:
        del rec["places"]


def finish(facts):
    """Positions clustered, turn-in XP gathered by level; per kind how many records know each field."""
    for (kind, rid, field), pts in facts.points.items():
        rec = facts.kinds[kind].setdefault(rid, {})
        if isinstance(field, str):
            rec[field] = cluster(pts)
        else:
            rec.setdefault(field[0], {})[field[1]] = cluster(pts)
    for qid, rec in facts.kinds["quests"].items():
        match_goals(facts, qid, rec)
        for key in [k for k in rec if k.startswith("xp") and k[2:].isdigit()]:
            rec.setdefault("xp", {})[int(key[2:])] = rec.pop(key)
    known = {}
    for kind, recs in facts.kinds.items():
        known[kind] = {"records": len(recs)}
        for rec in recs.values():
            for key in rec:
                known[kind][key] = known[kind].get(key, 0) + 1
    return known


def render(facts, header, inputs):
    out = ["-- " + line for line in header] + ["function HaploBox.GuideFacts() return {"]
    out.append("\tsource = %s," % lua_value({"eglink": inputs["eglink"], "fqdb": inputs["fqdb"], "races": inputs["races"]}))
    for kind in ("quests", "npcs", "objects", "items"):
        out.append("\t%s = {" % kind)
        for rid in sorted(facts.kinds[kind]):
            out.append("\t\t[%d] = %s," % (rid, lua_value(facts.kinds[kind][rid])))
        out.append("\t},")
    out.append("} end")
    return "\n".join(out) + "\n"


def provenance(facts, known, inputs):
    fields = {"%s:%d" % key: {f: (sorted(b, key=version) if isinstance(b, list) else b) for f, b in sorted(v.items())}
              for key, v in sorted(facts.source.items(), key=lambda kv: (kv[0][0], kv[0][1]))}
    unknown = {kind: {f: k["records"] - n for f, n in k.items() if f != "records"} for kind, k in known.items()}
    return json.dumps({"inputs": inputs, "known": known, "unknown": unknown, "counts": facts.counts, "fields": fields},
                      indent=1, sort_keys=True) + "\n"


def build(eglink_files, fqdb_files, race_table, inputs):
    """(GuideFacts.lua text, provenance JSON text) from the pinned inputs."""
    check_fqdb(fqdb_files)
    builds = eglink_builds(eglink_files)
    if not builds:
        sys.exit("no EG Link build folders under data/wowf at the pinned commit")
    facts = Facts()
    read_eglink(facts, builds, race_bits(race_table))
    for rec in facts.kinds["quests"].values():
        for kind in ("npcs", "objects"):
            starts, ends = rec.pop("starts_" + kind, None), rec.pop("ends_" + kind, None)
            if starts:
                rec.setdefault("starts", {})[kind] = starts
            if ends:
                rec.setdefault("ends", {})[kind] = ends
    for src in facts.source.values():
        for kind in ("npcs", "objects"):
            for side in ("starts", "ends"):
                if side + "_" + kind in src:
                    src[side + "." + kind] = src.pop(side + "_" + kind)
    known = finish(facts)
    header = [
        "Quest, NPC, object and item facts for the guide, by ID. Do not edit; run tools/guide_facts.py.",
        "%s EG Link output, commit %s." % (credit(builds), inputs["eglink"]),
        "ForeverQuestDB (CC0), commit %s; ChrRaces from the WoW Forever client, build %s." % (
            inputs["fqdb"], inputs["races"]),
        "A missing field is not known. before, seen, unseen, doneBy, xp, places and completedAt are",
        "observations (what players did and where they stood), never rules.",
        "A function, so the tables are built only when it is called (its code alone is loaded until then).",
    ]
    return render(facts, header, inputs), provenance(facts, known, inputs)


def option(name):
    args = sys.argv[1:]
    if name not in args or args.index(name) + 1 >= len(args):
        sys.exit("usage: python tools/guide_facts.py --eglink <clone> --fqdb <clone>")
    return args[args.index(name) + 1]


def main():
    eglink = pinned(option("--eglink"), EGLINK_PIN, "data/wowf")
    fqdb = pinned(option("--fqdb"), FQDB_PIN, "data")
    inputs = {"eglink": EGLINK_PIN, "fqdb": FQDB_PIN, "races": RACES_BUILD}
    lua, prov = build(eglink, fqdb, rows("ChrRaces", RACES_BUILD), inputs)
    OUT.write_text(lua, encoding="utf-8", newline="\n")
    PROVENANCE.write_text(prov, encoding="utf-8", newline="\n")
    known = json.loads(prov)["known"]
    print("wrote %s (%d bytes) and %s" % (OUT.name, len(lua.encode("utf-8")), PROVENANCE.name))
    for kind, fields in known.items():
        print("  %s: %s" % (kind, ", ".join("%s %d" % kv for kv in sorted(fields.items()))))


if __name__ == "__main__":
    main()
