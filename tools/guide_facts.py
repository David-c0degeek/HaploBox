"""Build GuideFacts.lua: HaploBox's own quest, NPC, object and item facts for WoW Forever.

Usage: python tools/guide_facts.py --eglink <clone> --fqdb <clone> [--records <file> ...]

Sources, each read as bytes from a pinned commit (git show), so local edits or untracked
files in a clone never reach the output:
- EG Link output (github.com/JIVESCORP/eg-link-output-wowf, CC BY 4.0, credit line in the
  header of the output): players' recordings, one folder per client build. Per record and
  field the newest build that has the field wins; a field a record lacks is not a value.
- ForeverQuestDB (github.com/Sempson/ForeverQuestDB, CC0): its agreed data/ only.
- The client table ChrRaces (wago.tools, as tools/flight_data.py reads client tables), for
  the race bit of each race (PlayableRaceBit) that a quest's race mask uses.
- Optionally the guide recorder's records of each account (--records, the account's
  WTF/Account/<account>/SavedVariables/HaploBox.lua after a logout or /reload), read as data:
  they come first, so where they state an objective's identity they win, and their givers,
  turn-ins, services, places, objectives seen ("seenGoals") and who saw each quest ("seenBy")
  add to the evidence. Their walked cells, the directions joined over every visit and
  account, go into GuideFacts.lua as walks for the walk graph, with the walks the guide arrow
  kept before the walk graph (HaploBoxDB.guidePaths; an account may hold only these).
- The client table UiMapAssignment (wago.tools, as ChrRaces), for the continent of each zone
  those kept walks name.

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
import hashlib
import json
import math
import pathlib
import re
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
FAR_CELL = 2 ** 19   # a walked cell this many cells from the origin or farther is damaged (as WalkGraph.lua reads it)
WALK_CELL = 20   # yards a walked cell's side (WalkGraph.lua's CELL)
FAR_YARDS = FAR_CELL * WALK_CELL   # a kept walk's coordinate this far out is damaged, checked before any division (comparisons also reject nan and inf)
DIRS = {(1, 0): 4, (1, -1): 2, (0, -1): 1, (-1, -1): 128, (-1, 0): 64, (-1, 1): 32, (0, 1): 16, (1, 1): 8}   # a step in cells (world x north, y west) -> its bit, as WalkGraph.lua's DIRS
QUEST_FIELDS = (("level", "level"), ("minLevel", "minLevel"), ("flags", "flags"), ("nextQuestId", "next"),
                ("startItemId", "startItem"))


def git(clone, *args):
    return subprocess.run(["git", "-C", str(clone), *args], check=True, capture_output=True).stdout


def pinned(clone, pin, prefix):
    """{path: bytes} of the tracked files under prefix at commit pin."""
    names = git(clone, "ls-tree", "-r", "--name-only", pin, "--", prefix).decode("utf-8").split()
    return {n: git(clone, "show", "%s:%s" % (pin, n)) for n in names}


def version(build):
    """A build's numbers for sorting; a recorded one ("recorded 1.60.1.71542") by its build."""
    return [int(p) for p in build.split(" ")[-1].split(".")]


def by_build(builds):
    return sorted(builds, key=lambda b: (version(b), b))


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
                for service in r.get("interactions") or ():
                    facts.add(kind, rid, "services", service, build)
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


# ---------------------------------------------------------------- recordings (GuideRecorder.lua)

RECORDS_VERSION = 1
MAX_ID = 2 ** 31   # client IDs and times stay below this
# the recorder's service names as EG Link names the same windows
SERVICE_NAMES = {"QUEST_GIVER": "QuestGiver", "VENDOR": "Merchant", "FLIGHT_MASTER": "TaxiNode", "TRAINER": "Trainer",
                 "BANKER": "Banker", "INNKEEPER": "Binder", "STABLEMASTER": "StableMaster", "AUCTIONEER": "Auctioneer",
                 "BATTLEMASTER": "BattleMaster"}
SEEN_KINDS = ("offered", "shared", "accepted", "turnedin")
SAVED_TOKEN = re.compile(r'\s+|--[^\n]*|"(?:\\.|[^"\\\n])*"|-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?|[A-Za-z_]\w*|[{}\[\]=,;]')
SAVED_ESCAPES = {"n": "\n", "r": "\r", "t": "\t", "\\": "\\", '"': '"', "'": "'", "\n": "\n"}
NAME = re.compile(r"[A-Za-z_]\w*")


def saved_variables(text):
    """The global tables of a SavedVariables file, read as data, never run: {name: value}. Only
    what the game writes there is understood (tables with whole-number or text keys, each key
    once, strings, finite numbers, true, false, nil); anything else raises ValueError, which
    names where in the file, never a value from it."""
    tokens, pos = [], 0
    while pos < len(text):
        m = SAVED_TOKEN.match(text, pos)
        if not m:
            raise ValueError("unexpected text at character %d" % pos)
        if not (m.group()[0].isspace() or m.group().startswith("--")):
            tokens.append((m.group(), pos))
        pos = m.end()
    at = [0]

    def peek(ahead=0):
        if at[0] + ahead >= len(tokens):
            raise ValueError("the file ends early")
        return tokens[at[0] + ahead][0]

    def fail(what):
        raise ValueError("%s at character %d" % (what, tokens[min(at[0], len(tokens) - 1)][1]))

    def take(want=None):
        t = peek()
        if want is not None and t != want:
            fail("expected %s" % want)
        at[0] += 1
        return t

    def escape(e):
        c = e.group(1)
        if c.isdigit() and int(c) < 256:
            return chr(int(c))
        if c in SAVED_ESCAPES:
            return SAVED_ESCAPES[c]
        fail("an unknown escape")

    def value(depth):
        if depth > 64:
            fail("tables nested too deep")
        t = take()
        if t == "{":
            out, n = {}, 0
            while peek() != "}":
                if peek() == "[":
                    take()
                    k = value(depth + 1)
                    if not (isinstance(k, str) or (isinstance(k, int) and not isinstance(k, bool))):
                        fail("a key that is no whole number or text")
                    take("]")
                    take("=")
                elif NAME.fullmatch(peek()) and peek(1) == "=":
                    k = take()
                    take("=")
                else:
                    n += 1
                    k = n
                if k in out:
                    fail("a key given twice")
                out[k] = value(depth + 1)
                if peek() in (",", ";"):
                    take()
                elif peek() != "}":
                    fail("expected , or }")
            take("}")
            return out
        if t.startswith('"'):
            return re.sub(r"\\(\d{1,3}|.|\n)", escape, t[1:-1])
        if t in ("true", "false", "nil"):
            return {"true": True, "false": False, "nil": None}[t]
        if re.fullmatch(r"-?\d+", t):
            return int(t)
        if re.fullmatch(r"-?\d+(?:\.\d+)?(?:[eE][-+]?\d+)?", t) and math.isfinite(float(t)):
            return float(t)
        at[0] -= 1
        fail("an unexpected word")

    out = {}
    while at[0] < len(tokens):
        if not NAME.fullmatch(peek()):
            fail("expected a name")
        name = take()
        take("=")
        out[name] = value(0)
    return out


def whole(v):
    return isinstance(v, int) and not isinstance(v, bool) and 0 < v < MAX_ID


def fraction(v):
    return isinstance(v, (int, float)) and not isinstance(v, bool) and 0 <= v <= 1   # also leaves out nan and huge numbers


def table(v):
    return v if isinstance(v, dict) else {}


def canonical(v):
    """A value as one text that does not depend on the order of its tables' keys."""
    if isinstance(v, dict):
        return "{" + ",".join(sorted(canonical(k) + "=" + canonical(x) for k, x in v.items())) + "}"
    return repr(v)


def unique(accounts):
    """The accounts' records once each, in an order that does not depend on how they were given."""
    keyed = {canonical(r): r for r in accounts}
    return [keyed[k] for k in sorted(keyed)]


def guide_records(text):
    """HaploBoxDB.guideRecords of one account's saved file; ValueError when the file cannot be
    read or holds no version 1 records with a sound build list. Damaged entries inside are
    dropped and counted by read_records."""
    r = table(saved_variables(text).get("HaploBoxDB")).get("guideRecords")
    if not (isinstance(r, dict) and r.get("v") == RECORDS_VERSION and isinstance(r.get("builds"), dict)):
        raise ValueError("no guide records of version %d" % RECORDS_VERSION)
    builds = r["builds"]
    if set(builds) != set(range(1, len(builds) + 1)) or any(isinstance(k, bool) for k in builds) or not all(
            isinstance(b, str) and re.fullmatch(r"\d+(\.\d+)+", b) for b in builds.values()):
        raise ValueError("a damaged build list")
    return r


def stamped(r, s):
    """The build a stamp (day x 256 + build index) names, else None."""
    return r["builds"].get(s % 256) if whole(s) else None


PLACE = re.compile(r"(\d{1,10}) ([01](?:\.\d{1,9})?) ([01](?:\.\d{1,9})?) (\d{1,10}) (\d{1,10})")   # IDs below 2^31
GOAL = re.compile(r"(\d{1,10}):([A-Za-z_]\w*):(\d{1,10})")
SEEN = re.compile(r"(%s):(\d*):(\d*):(Alliance|Horde|):(\d*)" % "|".join(SEEN_KINDS))


def point(r, p):
    """A recorded place "map x y n stamp" as ((uiMap, x, y), build, day), else None."""
    m = PLACE.fullmatch(p) if isinstance(p, str) else None
    if not m:
        return None
    at, s = (int(m[1]), float(m[2]), float(m[3])), int(m[5])
    b = stamped(r, s)
    if whole(at[0]) and fraction(at[1]) and fraction(at[2]) and whole(int(m[4])) and b:
        return at, b, s // 256
    return None


def read_records(facts, accounts):
    """Every account's records into the facts, before any other source. Givers, turn-ins,
    services, places and who saw each quest ("seenBy", "kind:race:class:faction:level" as
    recorded: offered, shared, accepted or turned in) add to the evidence; every objective seen
    keeps its places under its identity ("seenGoals", "index:type:amount"), and the newest one
    seen at an index is the objective whose places the quest's stated objective takes. Provenance
    names the builds ("recorded <build>"); times are never shipped. A damaged entry is dropped
    and counted. Duplicates collapse, so the order of the accounts and giving one twice change
    nothing."""
    accounts = unique(accounts)
    goals = {}   # (quest, index) -> (day, build numbers, build, type, need) of the newest sighting

    def dropped(what):
        facts.count("dropped", "recorded " + what)

    def places(r, kind, rid, field, pts):
        name = field if isinstance(field, str) else "%s.%s" % field
        for p in table(pts).values():
            got = point(r, p)
            if got is None:
                dropped("places")
                continue
            at, b, _ = got
            used = facts.source.setdefault((kind, rid), {}).setdefault(name, [])
            if "recorded " + b not in used:
                used.append("recorded " + b)
            if at not in facts.points.setdefault((kind, rid, field), []):
                facts.points[(kind, rid, field)].append(at)

    for r in accounts:
        for qid, q in table(r.get("quests")).items():
            if not (whole(qid) and isinstance(q, dict)):
                dropped("quests")
                continue
            for side in ("starts", "ends"):
                for kind in ("npcs", "objects"):
                    for rid, s in table(table(q.get(side)).get(kind)).items():
                        b = stamped(r, s)
                        if whole(rid) and b:
                            facts.add("quests", qid, side + "_" + kind, rid, "recorded " + b)
                        else:
                            dropped(side)
            for label, s in table(q.get("seen")).items():
                b = stamped(r, s)
                if b and isinstance(label, str) and SEEN.fullmatch(label):
                    facts.add("quests", qid, "seenBy", label, "recorded " + b)
                else:
                    dropped("seen")
            for key, pts in table(q.get("goals")).items():
                m = GOAL.fullmatch(key) if isinstance(key, str) else None
                index, kind, need = (int(m[1]), m[2], int(m[3])) if m else (0, "", 0)
                if not (whole(index) and whole(need) and isinstance(pts, dict)):
                    dropped("goals")
                    continue
                places(r, "quests", qid, ("seenGoals", key), pts)
                got = [(day, version(b), b) for _, b, day in filter(None, (point(r, p) for p in pts.values()))]
                if got:
                    seen = max(got) + (kind, need)   # the newest sighting; ties by type and amount
                    if seen > goals.get((qid, index), ()):
                        goals[(qid, index)] = seen
        for kind in ("npcs", "objects"):
            for rid, rec in table(r.get(kind)).items():
                if not (whole(rid) and isinstance(rec, dict)):
                    dropped(kind)
                    continue
                places(r, kind, rid, "points", rec.get("pts"))
                for name, s in table(rec.get("services")).items() if kind == "npcs" else ():
                    b = stamped(r, s)
                    if b and name in SERVICE_NAMES:
                        facts.add("npcs", rid, "services", SERVICE_NAMES[name], "recorded " + b)
                    else:
                        dropped("services")
    for (qid, index), (_, _, b, kind, need) in sorted(goals.items()):
        facts.goals[(qid, index)] = (kind, need, "recorded " + b)
        seen = facts.points.get(("quests", qid, ("seenGoals", "%d:%s:%d" % (index, kind, need))), [])
        facts.points.setdefault(("quests", qid, ("places", index)), []).extend(seen)
        src = facts.source.setdefault(("quests", qid), {})
        src["places.%d" % index] = list(src.get("seenGoals.%d:%s:%d" % (index, kind, need), []))
    facts.count("inputs", "recorded accounts", len(accounts))


def zone_continents(map_table):
    """{UiMapID: continent} from the client table UiMapAssignment (MapID: the continent the game's
    world positions name); a map assigned to several continents is left out."""
    seen = {}
    for row in map_table:
        seen.setdefault(int(row["UiMapID"]), set()).add(int(row["MapID"]))
    return {m: cs.pop() for m, cs in seen.items() if len(cs) == 1}


def guide_paths(text):
    """HaploBoxDB.guidePaths of one account's saved file: the walks the guide arrow kept before the
    walk graph, {zone: {"chain": n, "pts": {1: x, 2: y, 3: chain, ...}}} in world yards; {} when none."""
    return table(table(saved_variables(text).get("HaploBoxDB")).get("guidePaths"))


def walked_paths(all_paths, continents, out, counts):
    """The kept walks into out ({continent: {"x:y": directions}}): each point's cell is walked; two
    points of one chain one after the other in neighbouring cells give the first cell the step's
    direction. A damaged or missing point or a chain's change ends a run there, and the next good
    point starts another; a jump of more than one cell gives no step; a zone with no single
    continent is left out. counts gets the points used and dropped and the zones left out."""
    for paths in unique(all_paths):
        for zone, z in paths.items():
            c = continents.get(zone) if isinstance(zone, int) and not isinstance(zone, bool) else None
            pts = table(table(z).get("pts"))
            if c is None:
                counts["zones left out"] = counts.get("zones left out", 0) + 1
                continue
            cells, last, prev = out.setdefault(c, {}), None, None
            starts = sorted({(k - 1) // 3 * 3 + 1 for k in pts if isinstance(k, int) and not isinstance(k, bool) and k > 0})
            for i in starts:
                x, y, chain = pts.get(i), pts.get(i + 1), pts.get(i + 2)
                if prev != i - 3:   # a triple missing before this one: the run ends
                    last = None
                prev = i
                cell = None
                if all(isinstance(v, (int, float)) and not isinstance(v, bool) and -FAR_YARDS < v < FAR_YARDS for v in (x, y)) \
                        and isinstance(chain, int) and not isinstance(chain, bool):
                    cell = (math.floor(x / WALK_CELL), math.floor(y / WALK_CELL))
                    if max(abs(cell[0]), abs(cell[1])) >= FAR_CELL:
                        cell = None
                if cell is None:
                    counts["points dropped"] = counts.get("points dropped", 0) + 1
                    last = None
                    continue
                counts["points"] = counts.get("points", 0) + 1
                key = "%d:%d" % cell
                cells[key] = cells.get(key, 0)
                if last and last[1] == chain:
                    bit = DIRS.get((cell[0] - last[0][0], cell[1] - last[0][1]))
                    if bit:
                        from_key = "%d:%d" % last[0]
                        cells[from_key] |= bit
                last = (cell, chain)


def merge_walks(accounts, paths=(), continents=None, counts=None):
    """Every account's walked cells, for the walk graph: {continent: {"x:y": directions}}, the
    directions joined over every visit and account; a damaged cell, out of the walk graph's range
    or stamped with a build the account does not list, is left out (as WalkGraph.lua reads them).
    The guide arrow's kept walks (paths, see walked_paths) join them."""
    out = {}
    for r in unique(accounts):
        for c, cells in table(r.get("cells")).items():
            if not (isinstance(c, int) and not isinstance(c, bool) and 0 <= c < MAX_ID):
                continue
            for key, v in table(cells).items():
                if not (isinstance(key, str) and re.fullmatch(r"-?\d{1,6}:-?\d{1,6}", key) and isinstance(v, int)
                        and not isinstance(v, bool) and v >= 0 and stamped(r, v // 256)
                        and all(abs(int(a)) < FAR_CELL for a in key.split(":"))):
                    continue
                cells_c = out.setdefault(c, {})
                cells_c[key] = cells_c.get(key, 0) | v % 256
    walked_paths(paths, continents or {}, out, {} if counts is None else counts)
    return out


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


def render(facts, header, inputs, walks):
    out = ["-- " + line for line in header] + ["function HaploBox.GuideFacts() return {"]
    out.append("\tsource = %s," % lua_value({k: inputs[k] for k in ("eglink", "fqdb", "races", "maps", "records") if k in inputs}))
    for kind in ("quests", "npcs", "objects", "items"):
        out.append("\t%s = {" % kind)
        for rid in sorted(facts.kinds[kind]):
            out.append("\t\t[%d] = %s," % (rid, lua_value(facts.kinds[kind][rid])))
        out.append("\t},")
    out.append("\twalks = {")
    for c in sorted(walks):
        out.append("\t\t[%d] = %s," % (c, lua_value(walks[c])))
    out.append("\t},")
    out.append("} end")
    return "\n".join(out) + "\n"


def provenance(facts, known, inputs):
    fields = {"%s:%d" % key: {f: (by_build(b) if isinstance(b, list) else b) for f, b in sorted(v.items())}
              for key, v in sorted(facts.source.items(), key=lambda kv: (kv[0][0], kv[0][1]))}
    unknown = {kind: {f: k["records"] - n for f, n in k.items() if f != "records"} for kind, k in known.items()}
    return json.dumps({"inputs": inputs, "known": known, "unknown": unknown, "counts": facts.counts, "fields": fields},
                      indent=1, sort_keys=True) + "\n"


def build(eglink_files, fqdb_files, race_table, inputs, accounts=(), paths=(), map_table=()):
    """(GuideFacts.lua text, provenance JSON text) from the pinned inputs, the accounts' checked
    records (guide_records) and their kept walks (guide_paths, placed by UiMapAssignment rows)."""
    check_fqdb(fqdb_files)
    builds = eglink_builds(eglink_files)
    if not builds:
        sys.exit("no EG Link build folders under data/wowf at the pinned commit")
    facts = Facts()
    read_records(facts, accounts)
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
        "ForeverQuestDB (CC0), commit %s; ChrRaces and UiMapAssignment from the WoW Forever client, build %s." % (
            inputs["fqdb"], inputs["races"]),
        "A missing field is not known. before, seen, unseen, doneBy, xp, places, completedAt, seenBy and seenGoals are",
        "observations (what players did and where they stood), never rules.",
        "A function, so the tables are built only when it is called (its code alone is loaded until then).",
    ]
    facts.counts["walks"] = {}
    walks = merge_walks(accounts, paths, zone_continents(map_table), facts.counts["walks"])
    return render(facts, header, inputs, walks), provenance(facts, known, inputs)


USAGE = "usage: python tools/guide_facts.py --eglink <clone> --fqdb <clone> [--records <SavedVariables/HaploBox.lua> ...]"


def option(name):
    args = sys.argv[1:]
    if name not in args or args.index(name) + 1 >= len(args):
        sys.exit(USAGE)
    return args[args.index(name) + 1]


def options(name):
    """Every value given after name; a name with no value after it stops with the usage."""
    args = sys.argv[1:]
    out = []
    for i, a in enumerate(args):
        if a == name:
            if i + 1 >= len(args) or args[i + 1].startswith("--"):
                sys.exit(USAGE)
            out.append(args[i + 1])
    return out


def records_revision(accounts, paths=()):
    """An anonymous name for the records and kept walks given: the first 12 hex digits of the
    SHA-256 of their canonical text, so the same ones in any order give the same name."""
    text = "\n".join([canonical(r) for r in unique(accounts)] + ["paths " + canonical(p) for p in unique(paths)])
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:12]


def main():
    eglink = pinned(option("--eglink"), EGLINK_PIN, "data/wowf")
    fqdb = pinned(option("--fqdb"), FQDB_PIN, "data")
    accounts, paths = [], []
    for path in options("--records"):
        try:
            text = pathlib.Path(path).read_text(encoding="utf-8")
            kept = guide_paths(text)
            # an account from before the recorder may hold only kept walks; damaged records still stop the build
            if kept and table(saved_variables(text).get("HaploBoxDB")).get("guideRecords") is None:
                paths.append(kept)
                continue
            accounts.append(guide_records(text))
            paths.append(kept)
        except (OSError, UnicodeDecodeError, ValueError) as e:
            sys.exit("%s: %s" % (path, e))
    inputs = {"eglink": EGLINK_PIN, "fqdb": FQDB_PIN, "races": RACES_BUILD, "maps": RACES_BUILD}
    if accounts or paths:
        inputs["records"] = records_revision(accounts, paths)
    lua, prov = build(eglink, fqdb, rows("ChrRaces", RACES_BUILD), inputs, accounts, paths,
                      rows("UiMapAssignment", RACES_BUILD))
    OUT.write_text(lua, encoding="utf-8", newline="\n")   # every output worked out before any is written
    PROVENANCE.write_text(prov, encoding="utf-8", newline="\n")
    known = json.loads(prov)["known"]
    print("wrote %s (%d bytes) and %s" % (OUT.name, len(lua.encode("utf-8")), PROVENANCE.name))
    for kind, fields in known.items():
        print("  %s: %s" % (kind, ", ".join("%s %d" % kv for kv in sorted(fields.items()))))


if __name__ == "__main__":
    main()
