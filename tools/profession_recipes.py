"""Build ProfessionRecipes.lua: each profession's ranks and recipes, for the profession guides.

Usage: python tools/profession_recipes.py --whatstraining <clone>

Reads What's Training's WoW Forever tables (MIT, Crafting/Recipes/Camelot/*.lua) of a clone.
A recipe is offered for learning only when nothing in its row but its skill decides whether a
character can learn it: a trainer teaches it, or a vendor sells it, not bound, for no
reputation or merchant favor. A row that asks for more, or whose source is a drop, a quest or
not known, is kept with its skill alone: it counts once the character knows it. A field this
script does not know stops it.
"""
import argparse
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "ProfessionRecipes.lua"
LINES = {129, 164, 165, 171, 182, 185, 186, 197, 202, 333, 356, 393}
FIELDS = {"skill", "spell", "source", "creates", "teach", "bound", "vendors", "cost", "reputation", "merchantFavor",
          "quests", "count", "rank", "level", "faction", "side", "autoLearned"}
# one family of items every profession has, the gathering ones too (learned at 20, 140 and 300):
# nothing shows that making one again and again raises a skill, so a path never makes them
FAMILY = range(279938, 279991)
CAP = {"Journeyman": 150, "Expert": 225, "Artisan": 300}
TOKEN = re.compile(r'\s*(?:--[^\n]*\n)?\s*("(?:[^"\\]|\\.)*"|[{}\[\]=,]|-?\d+(?:\.\d+)?|[A-Za-z_][\w.]*)')


def tokens(text):
    out, at = [], 0
    text = text.rstrip()
    while at < len(text):
        m = TOKEN.match(text, at)
        if not m:
            sys.exit("cannot read: " + text[at:at + 60])
        out.append(m.group(1))
        at = m.end()
    return out


def value(toks, i):
    """The Lua value at toks[i] (a table: its list, or its fields) and the index after it."""
    t = toks[i]
    if t != "{":
        if t[0] == '"':
            return t[1:-1], i + 1
        if t in ("true", "false"):
            return t == "true", i + 1
        return (int(t) if re.fullmatch(r"-?\d+", t) else t), i + 1
    items, fields, i = [], {}, i + 1
    while toks[i] != "}":
        if toks[i + 1] == "=":
            fields[toks[i]], i = value(toks, i + 2)
        else:
            v, i = value(toks, i)
            items.append(v)
        if toks[i] == ",":
            i += 1
    if items and fields:
        sys.exit("a table with both a list and fields")
    return (fields or items), i + 1


def read(path):
    m = re.search(r"ns\.Recipes\[(\d+)\] = (\{.*\})", path.read_text(encoding="utf-8"), re.S)
    if not m:
        sys.exit("no recipe table in " + str(path))
    rows, _ = value(tokens(m.group(2)), 0)
    for r in rows:
        unknown = set(r) - FIELDS
        if unknown or not isinstance(r.get("spell"), int) or not isinstance(r.get("skill"), int):
            sys.exit("%s: a row with fields this script does not know: %s" % (path.name, r))
    return int(m.group(1)), rows


def by_side(places, key):
    """{"Alliance": IDs, "Horde": IDs} of places; one without a faction serves both."""
    return {side: sorted({p[key] for p in places if p.get("faction", side) == side}) for side in ("Alliance", "Horde")}


def lua_sides(sides):
    return ", ".join("%s = { %s }" % (s, ", ".join(map(str, ids))) for s, ids in sides.items() if ids)


def learnable(r):
    """"trainer", "vendor", or None when more than the skill decides."""
    source = r.get("source", [])
    if r.keys() & {"reputation", "merchantFavor", "level"}:
        return None
    if "trainer" in source:
        return "trainer"
    if "vendor" in source and r.get("bound") is False and r.get("vendors"):
        return "vendor"
    return None


def build(data, commit):
    """The Lua file of {skill line: rows}."""
    out = [
        "-- Profession ranks and recipes on WoW Forever, from What's Training (Crafting/Recipes/Camelot at",
        "-- %s), MIT License, Copyright (c) 2019: see Licenses/WhatsTraining-LICENSE.txt. Do not edit;" % commit,
        "-- run tools/profession_recipes.py. Per skill line: ranks (skill and level needed, the cap it gives,",
        "-- its cost at a trainer, or its book's item and vendors or its quests, per faction); trainer: spell,",
        "-- skill, cost in turn; vendor: { spell, skill, its sellers per faction }; other: spell, skill in turn",
        "-- of the recipes that ask for more than skill.",
        "HaploBox.PROFESSIONS = {",
    ]
    for line, rows in sorted(data.items()):
        ranks, trainer, vendor, other = [], [], [], []
        for r in sorted(rows, key=lambda r: (r["skill"], r["spell"])):
            if r.get("creates") in FAMILY:
                continue
            side = r.get("side") or r.get("faction")
            if "rank" in r:
                if "trainer" in r["source"]:
                    how = "cost = %d" % r["cost"]
                elif "vendor" in r["source"]:
                    how = "item = %d, vendors = { %s }" % (r["teach"], lua_sides(by_side(r["vendors"], "npc")))
                else:
                    how = "quests = { %s }" % lua_sides(by_side(r["quests"], "id"))
                ranks.append("{ skill = %d, cap = %d, level = %d, %s }"
                             % (r["skill"], CAP[r["rank"]], r["level"], how))
                continue
            how = learnable(r)
            if how == "trainer" and not side:
                trainer.append("%d,%d,%d" % (r["spell"], r["skill"], r.get("cost", 0)))
            elif how == "vendor":
                sides = by_side(r["vendors"], "npc")
                vendor.append("{ %d, %d, %s }" % (r["spell"], r["skill"], lua_sides({s: v for s, v in sides.items() if not side or s == side})))
            else:
                other.append("%d,%d" % (r["spell"], r["skill"]))
        if len(ranks) != 3:
            sys.exit("skill line %d: %d ranks, not 3" % (line, len(ranks)))
        out.append("\t[%d] = {" % line)
        out.append("\t\tranks = {\n\t\t\t%s,\n\t\t}," % ",\n\t\t\t".join(ranks))
        out.append("\t\ttrainer = { %s }," % ",".join(trainer))
        out.append("\t\tvendor = {%s\n\t\t}," % "".join("\n\t\t\t%s," % v for v in vendor))
        out.append("\t\tother = { %s }," % ",".join(other))
        out.append("\t},")
    out.append("}")
    return "\n".join(out) + "\n"


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--whatstraining", required=True, type=pathlib.Path)
    clone = args.parse_args().whatstraining
    commit = subprocess.run(["git", "-C", str(clone), "rev-parse", "--short", "HEAD"], capture_output=True, text=True, check=True).stdout.strip()
    data = dict(read(p) for p in sorted((clone / "Crafting" / "Recipes" / "Camelot").glob("*.lua")))
    if set(data) != LINES:
        sys.exit("expected the professions %s, got %s" % (sorted(LINES), sorted(data)))
    OUT.write_text(build(data, commit), encoding="utf-8", newline="\n")
    print("%s: %d professions, %d rows, %d bytes" % (OUT.name, len(data), sum(map(len, data.values())), OUT.stat().st_size))


if __name__ == "__main__":
    main()
