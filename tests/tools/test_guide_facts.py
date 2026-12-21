"""Self-test of tools/guide_facts.py on small made-up sources (tests/run.py runs it)."""
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "tools"))
import guide_facts  # noqa: E402
from lupa import lua51  # noqa: E402

RACES = [{"ID": "1", "PlayableRaceBit": "0"}, {"ID": "3", "PlayableRaceBit": "2"}, {"ID": "95", "PlayableRaceBit": "32"},
         {"ID": "12", "PlayableRaceBit": "-1"}]
INPUTS = {"eglink": "e" * 40, "fqdb": "f" * 40, "races": "1.0.0.1"}


CREDIT = "Data from someone, licensed under CC BY 4.0."


def files(builds):
    """EG Link files at data/wowf/<build>/<name> from {build: {name: data}}, each with the credit line."""
    return {"data/wowf/%s/%s" % (b, n): json.dumps({**d, "meta": {"attribution": CREDIT}}).encode("utf-8")
            for b, ds in builds.items() for n, d in ds.items()}


def facts(builds, fqdb=None):
    lua, prov = guide_facts.build(files(builds), fqdb or {"data/quests.json": b"{}"}, RACES, INPUTS)
    rt = lua51.LuaRuntime(unpack_returned_tuples=True)
    rt.execute("HaploBox = {}")
    rt.execute(lua)
    return rt.globals().HaploBox.GuideFacts(), json.loads(prov), lua


def quests(qs):
    return {"quests.enUS.json": {"quests": qs}}


def at(x, y, m=1429):
    return {"instance": 0, "uiMap": m, "mapX": x, "mapY": y, "worldX": 1.0, "worldY": 2.0}


def newest_field_wins():
    old = quests({"1": {"level": 5, "flags": 8, "minLevel": 2, "objectives": [{"type": "monster", "objectId": 7, "amount": 3}]}})
    new = quests({"1": {"level": 6, "minLevel": 2, "objectives": []}})
    g, prov, _ = facts({"1.60.1.70000": old, "1.60.1.71000": new})
    q = g.quests[1]
    assert (q.level, q.flags, q.minLevel) == (6, 8, 2), (q.level, q.flags, q.minLevel)
    assert len(q.objectives) == 0, "an empty list is a value"
    assert q.next is None, "a field no build states stays missing"
    assert (g.source.eglink, g.source.fqdb, g.source.races) == ("e" * 40, "f" * 40, "1.0.0.1"), "the inputs it was built from"
    src = prov["fields"]["quests:1"]
    assert src["level"] == "1.60.1.71000" and src["flags"] == "1.60.1.70000", src
    conflicts = prov["counts"]["conflicts"]
    assert conflicts == {"quests.level": 1, "quests.objectives": 1}, conflicts
    assert prov["unknown"]["quests"]["flags"] == 0 and "next" not in prov["known"]["quests"], prov["unknown"]
    assert prov["counts"]["inputs"]["1.60.1.70000 quests.enUS.json quests"] == 1, prov["counts"]["inputs"]


def objectives_as_stated():
    g, _, _ = facts({"1.60.1.1": quests({
        "1": {"objectives": [{"typeId": 14, "objectId": 900, "storageIndex": 0, "id": 5}]},
        "2": {"objectives": [{"type": "monster", "typeId": 0, "objectId": 6, "amount": 10},
                             {"type": "criteriaTree", "typeId": 14, "objectId": 901}]},
        "3": {"objectives": []}})})
    only = g.quests[1].objectives[1]
    assert (only.type, only.typeId, only.objectId, only.storageIndex, only.id, only.amount) == (None, 14, 900, 0, 5, None)
    mixed = g.quests[2].objectives
    assert (mixed[1].type, mixed[1].amount, mixed[2].type, mixed[2].amount) == ("monster", 10, "criteriaTree", None)
    assert len(g.quests[3].objectives) == 0


def race_masks():
    g, _, _ = facts({"1.60.1.1": quests({"1": {"raceMask": "0000000100000005"}, "2": {"raceMask": "ffffffffffffffff"}})})
    assert list(g.quests[1].races.values()) == [1, 3, 95], list(g.quests[1].races.values())
    assert g.quests[2].races is True


def observations_stay_observations():
    pre = {"quest_prerequisites.json": {"quests": {"9": {"before": [7, 8], "characters": 3, "members": 2}}}}
    scan = {"quest_scan.json": {"described": {"9": {"factions": {"Horde": 2}, "noDataFactions": {"Alliance": 3}}}}}
    g, _, lua = facts({"1.60.1.1": {**pre, **scan}, "1.60.1.2": pre})
    q = g.quests[9]
    assert list(q.before.before.values()) == [7, 8] and (q.before.members, q.before.characters) == (2, 3)
    assert q.seen.Horde == 2 and q.unseen.Alliance == 3
    assert set(q.keys()) == {"before", "seen", "unseen"}, list(q.keys())
    g, _, _ = facts({"1.60.1.1": {"quest_scan.json": {"described": {"9": {"factions": {"Horde": 1}}}},
                                  "quest_prerequisites.json": {"quests": {"9": {"members": 2}}}}})
    assert g.quests[9].unseen is None and g.quests[9].before.before is None, "missing parts stay missing"


def turn_ins_and_objective_places():
    d = {"turn_ins.json": {"quests": {"6": [{"faction": "Alliance", "race": "Human", "level": 5, "xp": 550},
                                            {"faction": "Horde", "level": 7}]}},
         "quests.enUS.json": {"quests": {"6": {"objectives": [{"type": "monster", "objectId": 3, "amount": 2}]}}},
         "objectives.json": {"quests": {"6": {"1": {"type": "monster", "required": 2,
                                                   "positions": [at(0.4, 0.3), at(0, 0, 0)]}}},
                             "completed": {"7": {"positions": [at(0.1, 0.2)]}}},
         "creature_details.enUS.json": {"creatures": {"8": {"name": "Bob", "title": "Cook"}}}}
    g, prov, _ = facts({"1.60.1.1": d})
    q = g.quests[6]
    assert sorted(q.doneBy.values()) == ["Alliance", "Horde", "Human"] and q.xp[5] == 550 and q.xp[7] is None
    assert q.places[1][1][2] == 0.4 and len(q.places[1]) == 1
    assert g.quests[7].completedAt[1][3] == 0.2
    assert g.npcs[8].name == "Bob" and g.npcs[8].title is None
    assert prov["fields"]["quests:6"]["places.1"] == ["1.60.1.1"], prov["fields"]["quests:6"]


def objective_places_by_matching_goal():
    stated = quests({"1": {"objectives": [
        {"type": "item", "objectId": 50, "amount": 5, "storageIndex": 2},
        {"type": "monster", "objectId": 60, "amount": 8, "storageIndex": 0},
        {"type": "criteriaTree", "objectId": 70, "storageIndex": 1},
        {"type": "gameObject", "objectId": 80, "amount": 1},
        {"objectId": 90}]}})
    new = {**stated, "objectives.json": {"quests": {"1": {
        "1": {"type": "item", "required": 5, "positions": [at(0.1, 0.1)]},
        "2": {"type": "monster", "required": 6, "positions": [at(0.2, 0.2)]},
        "3": {"type": "reputation", "required": 1, "positions": [at(0.3, 0.3)]},
        "4": {"type": "object", "required": 1, "positions": [at(0.4, 0.4)]},
        "5": {}}}}}
    old = {"objectives.json": {"quests": {"1": {
        "1": {"type": "item", "required": 5, "positions": [at(0.6, 0.6)]},
        "4": {"type": "monster", "required": 1, "positions": [at(0.7, 0.7)]}}}}}
    g, prov, _ = facts({"1.60.1.2": new, "1.60.1.1": old})
    o = g.quests[1].objectives
    assert (o[1].index, o[2].index, o[3].index, o[4].index, o[5].index) == (1, None, None, 4, None), \
        "only goals that match by type and amount; none without them"
    assert prov["fields"]["quests:1"]["objectives.1.index"] == "1.60.1.2", "the build that saw the goal"
    p = g.quests[1].places
    assert len(p[1]) == 2 and p[4][1][2] == 0.4 and p[2] is None and p[3] is None, "places only for a matched objective"
    assert prov["counts"]["conflicts"]["quests.goal"] == 1, "an older build's other objective at index 4 is not added"
    assert prov["counts"]["dropped"]["places"] == 2 and "places.2" not in prov["fields"]["quests:1"], prov["counts"]


def positions():
    npcs = {"npcs.json": {"npcs": {"5": {"name": "Ann", "side": "Alliance", "interactions": ["Merchant"],
                                         "positions": [at(0.5, 0.5), at(0.5004, 0.5002), at(0.2, 0.2, 0), at(1.5, 0.1),
                                                       {"map": 0, "uiMap": 1429, "x": -9000, "y": 80}],
                                         "offers": {"3": {}}, "takes": {"4": {}}}}}}
    g, prov, _ = facts({"1.60.1.1": npcs})
    n = g.npcs[5]
    assert n.name == "Ann" and n.side == "Alliance" and n.services[1] == "Merchant"
    assert len(n.points) == 1 and n.points[1][1] == 1429, "near visits are one place, bad positions dropped"
    assert prov["counts"]["dropped"]["positions"] == 3, prov["counts"]
    assert g.quests[3].starts.npcs[1] == 5 and g.quests[4].ends.npcs[1] == 5


def items_and_objects():
    d = {"vendors.json": {"vendors": {"66": {"entries": {"item:2320": {"itemId": 2320}}}}},
         "loot.json": {"sources": {"npc:103|quest": {"items": {"750": {"drops": 1}, "751": {"drops": 0}}},
                                   "object:1731|spell:2575": {"items": {"2770": {"drops": 2}}}}},
         "object_details.enUS.json": {"objects": {"1731": {"name": "Copper Vein", "data": [0]}}}}
    g, _, _ = facts({"1.60.1.1": d})
    items = g["items"]   # lupa tables have an items() method
    assert items[2320].vendors[1] == 66 and items[750].npcs[1] == 103 and items[751] is None
    assert items[2770].objects[1] == 1731 and g.objects[1731].name == "Copper Vein"


def repeat_build_same_bytes():
    b = {"1.60.1.1": quests({"1": {"level": 2}}), "1.60.1.2": {"npcs.json": {"npcs": {"5": {"name": 'A "q"\\b'}}}}}
    assert guide_facts.build(files(b), {}, RACES, INPUTS) == guide_facts.build(files(b), {}, RACES, INPUTS)
    g, _, lua = facts(b)
    assert g.npcs[5].name == 'A "q"\\b'
    assert CREDIT in lua.splitlines()[1], lua.splitlines()[1]


def fqdb_data_stops_the_build():
    try:
        facts({"1.60.1.1": quests({})}, {"data/quests.json": b'{"1": {}}'})
    except SystemExit as e:
        assert "add its reader" in str(e), e
    else:
        raise AssertionError("agreed ForeverQuestDB data was ignored")


def pinned_bytes_only():
    tmp = pathlib.Path(tempfile.mkdtemp())
    try:
        def git(*args):
            return subprocess.run(["git", "-C", str(tmp), *args], check=True, capture_output=True).stdout.decode().strip()
        git("init", "-q")
        (tmp / "data").mkdir()
        (tmp / "data" / "a.json").write_text("1")
        git("add", ".")
        git("-c", "user.name=t", "-c", "user.email=t@t", "commit", "-qm", "a")
        pin = git("rev-parse", "HEAD")
        (tmp / "data" / "a.json").write_text("2")
        (tmp / "data" / "b.json").write_text("3")
        assert guide_facts.pinned(tmp, pin, "data") == {"data/a.json": b"1"}
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def saved(value, indent="\t"):
    """A value as the game writes it into a SavedVariables file."""
    if isinstance(value, dict):
        lines = ["{"]
        for k, v in value.items():
            key = '["%s"]' % k if isinstance(k, str) else "[%d]" % k
            lines.append("%s%s = %s," % (indent, key, saved(v, indent + "\t")))
        return "\n".join(lines + [indent[:-1] + "}"])
    if isinstance(value, list):
        return "{\n" + "".join("%s%s, -- [%d]\n" % (indent, saved(v, indent + "\t"), i)
                                for i, v in enumerate(value, 1)) + indent[:-1] + "}"
    if value is True or value is False:
        return "true" if value else "false"
    if isinstance(value, str):
        return '"%s"' % value.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")
    return repr(value)


def account(records, other=None):
    return "\nHaploBoxDB = %s\nHaploBoxDBPer = %s\n" % (saved({"profiles": {"Default": {"x": 1}}, "guideRecords": records}),
                                                        saved(other or {"a": [1, 2]}))


D1, D2 = 20442, 20443   # days
BUILD = "1.60.1.71542"


def S(day, b=1):
    return day * 256 + b


def pt(x, y, n=1, day=D1, b=1):
    return "1429 %.3f %.3f %d %d" % (x, y, n, S(day, b))


def recorded(starts=None, goals=None, services=None, seen=None, cells=None, builds=(BUILD,), pts=None):
    return {"v": 1, "builds": list(builds),
            "quests": {42: {"starts": {"npcs": starts or {}}, "goals": goals or {}, "seen": seen or {}}},
            "npcs": {9001: {"pts": pts or [pt(0.4, 0.6, 2)], "services": services or {}}},
            "objects": {}, "cells": cells or {}}


def saved_file_as_data():
    text = account(recorded(), {"note": 'say "hi"\\ \n', "neg": -3.5, "list": ["a", True, False]})
    sv = guide_facts.saved_variables(text)
    assert sv["HaploBoxDBPer"]["note"] == 'say "hi"\\ \n' and sv["HaploBoxDBPer"]["neg"] == -3.5
    assert sv["HaploBoxDBPer"]["list"] == {1: "a", 2: True, 3: False}
    r = guide_facts.guide_records(text)
    assert r["npcs"][9001]["pts"][1] == pt(0.4, 0.6, 2), r["npcs"]
    for bad in ('HaploBoxDB = { os.execute("x") }', "HaploBoxDB = function() end", 'HaploBoxDB = { ["a"] = 1',
                "HaploBoxDB = { [1] = 0x10 }", account({**recorded(), "v": 2}), account({**recorded(), "builds": ["x"]}),
                "HaploBoxDB = {}", 'HaploBoxDB = { [{}] = 1 }', 'HaploBoxDB = { [1.5] = 1 }', 'HaploBoxDB = { [true] = 1 }',
                'HaploBoxDB = { "a\\q" }', 'HaploBoxDB = { a = 1, a = 2 }', "HaploBoxDB = { 1 2 }", "HaploBoxDB = { 1e999 }",
                'HaploBoxDB = { guideRecords = { v = 1, builds = { ["a"] = "1.60.1.1", [1] = "1.60.1.1" } } }'):
        try:
            guide_facts.guide_records(bad)
        except ValueError as e:
            assert "1.60" not in str(e) and "execute" not in str(e), "no saved value in the message: %s" % e
            continue
        raise AssertionError("read: " + bad[:40])
    damaged = recorded()
    damaged["quests"] = {42: {"starts": 42, "seen": {"x": 5}, "goals": {"1:monster": [pt(0.5, 0.5)]}},
                         43: {"starts": {"npcs": {9001: S(D1, 7)}}}, "q": {}}
    damaged["npcs"] = {9001: {"pts": [[1429, 0.5, 0.5, 1, S(D1)], "1429 1.500 0.500 1 %d" % S(D1), "1429 %d 0.500 1 %d" % (10 ** 400, S(D1)),
                              "1429 . 0.500 1 %d" % S(D1), "1429 0.1.2 0.500 1 %d" % S(D1), pt(0.5, 0.5, day=D1, b=9), pt(0.5, 0.5)],
                              "services": {"VENDOR": 3}}}
    lua, prov = guide_facts.build(files({"1.60.1.1": quests({})}), {}, RACES, INPUTS, [guide_facts.guide_records(account(damaged))])
    dropped = json.loads(prov)["counts"]["dropped"]
    assert dropped == {"recorded quests": 1, "recorded seen": 1, "recorded goals": 1, "recorded starts": 1,
                       "recorded places": 6, "recorded services": 1}, dropped
    many = ["1.60.1.%d" % i for i in range(1, 12)]
    assert len(guide_facts.guide_records(account(recorded(builds=many)))["builds"]) == 11, "ten builds and more"
    assert "[9001] = {points = {{1429, 0.5, 0.5}}}" in lua, "the sound place stays"


def records_win_and_merge():
    eg = {"quests.enUS.json": {"quests": {"42": {"objectives": [{"type": "monster", "objectId": 7, "amount": 6}]}}},
          "objectives.json": {"quests": {"42": {"1": {"type": "monster", "required": 6, "positions": [at(0.9, 0.9)]}}}},
          "npcs.json": {"npcs": {"9001": {"interactions": ["Trainer"], "positions": [at(0.4001, 0.6)], "offers": {"42": {}}}}}}
    a = recorded(starts={9001: S(D1)}, services={"VENDOR": S(D1)},
                 seen={"accepted:1:2:Alliance:9": S(D1), "shared:3:4::": S(D1)},
                 goals={"1:monster:5": [pt(0.1, 0.1, 1)]})
    b = recorded(starts={9002: S(D2)},
                 goals={"1:monster:6": [pt(0.2, 0.2, 1, D2)],
                        "2:monster:x": [pt(0.3, 0.3)]})
    ra, rb = (guide_facts.guide_records(account(x)) for x in (a, b))

    def run(*accounts):
        return guide_facts.build(files({"1.60.1.1": eg}), {}, RACES, INPUTS, accounts)
    lua, prov = run(ra, rb)
    assert run(rb, ra) == (lua, prov), "the order of the accounts changes nothing"
    assert run(ra, rb, ra, rb) == (lua, prov), "an account given twice changes nothing"
    rt = lua51.LuaRuntime(unpack_returned_tuples=True)
    rt.execute("HaploBox = {}")
    rt.execute(lua)
    g = rt.globals().HaploBox.GuideFacts()
    q = g.quests[42]
    assert sorted(q.starts.npcs.values()) == [9001, 9002], "givers from both accounts and EG Link"
    assert sorted(q.seenBy.values()) == ["accepted:1:2:Alliance:9", "shared:3:4::"], "each kind as seen, unknown parts empty"
    assert sorted(g.npcs[9001].services.values()) == ["Merchant", "Trainer"], "services joined"
    assert q.objectives[1].index == 1 and len(q.places[1]) == 2, "the newest sighting's objective (amount 6) matches"
    assert sorted(p[2] for p in q.places[1].values()) == [0.2, 0.9], "its places from both sources"
    assert q.seenGoals["1:monster:5"][1][2] == 0.1 and q.seenGoals["1:monster:6"][1][2] == 0.2, "every objective seen kept"
    assert str(S(D1)) not in lua and str(S(D1)) not in prov, "no stamps shipped"
    p = json.loads(prov)
    src = p["fields"]["quests:42"]
    assert src["starts.npcs"] == ["1.60.1.1", "recorded " + BUILD], src
    assert src["objectives.1.index"] == "recorded " + BUILD, src
    assert p["counts"]["dropped"]["recorded goals"] == 1, "the amount that is no number"
    assert "2:monster:x" not in lua, "nor its places"
    big = recorded(goals={"2147483646:monster:2147483646": ["2147483646 0.500 0.500 2147483646 %d" % S(D1)]})
    lua, _ = guide_facts.build(files({"1.60.1.1": eg}), {}, RACES, INPUTS, [guide_facts.guide_records(account(big))])
    assert "2147483646" in lua, "the largest IDs the recorder keeps are read"


def recorded_evidence_kept():
    eg = {"quests.enUS.json": {"quests": {"42": {"objectives": [{"type": "monster", "objectId": 7, "amount": 6}]}}}}
    a = recorded(goals={"1:monster:5": [pt(0.1, 0.1, 1)]},
                 starts={9001: S(D1)})
    b = recorded(builds=("1.61.0.1",), pts=[pt(0.4, 0.6, 3, D2)])
    lua, prov = guide_facts.build(files({"1.60.1.1": eg}), {}, RACES, INPUTS,
                                  [guide_facts.guide_records(account(x)) for x in (a, b)])
    rt = lua51.LuaRuntime(unpack_returned_tuples=True)
    rt.execute("HaploBox = {}")
    rt.execute(lua)
    q = rt.globals().HaploBox.GuideFacts().quests[42]
    assert q.objectives[1].index is None and q.places is None, "another amount: not the stated objective's places"
    assert q.seenGoals["1:monster:5"][1][2] == 0.1, "but kept as seen"
    lua, prov = guide_facts.build(files({"1.60.1.1": quests({})}), {}, RACES, INPUTS, [guide_facts.guide_records(account(a))])
    assert "seenGoals" in lua and "starts = {npcs = {9001}}" in lua, "a quest only the recorder saw"
    _, prov = guide_facts.build(files({"1.60.1.1": quests({})}), {}, RACES, INPUTS,
                                [guide_facts.guide_records(account(x)) for x in (a, b)])
    assert json.loads(prov)["fields"]["npcs:9001"]["points"] == ["recorded " + BUILD, "recorded 1.61.0.1"], \
        "one place, seen in two builds"
    c = recorded(builds=("1.61.0.1",),
                 goals={"1:monster:5": [pt(0.3, 0.3, 1, D2)]})
    five = quests({"42": {"objectives": [{"type": "monster", "objectId": 7, "amount": 5}]}})
    _, prov = guide_facts.build(files({"1.60.1.1": five}), {}, RACES, INPUTS,
                                [guide_facts.guide_records(account(x)) for x in (a, c)])
    assert json.loads(prov)["fields"]["quests:42"]["places.1"] == ["recorded " + BUILD, "recorded 1.61.0.1"], \
        "the objective's places name every build they were seen in"
    sys.argv = ["guide_facts.py", "--records"]
    try:
        guide_facts.options("--records")
    except SystemExit:
        pass
    else:
        raise AssertionError("--records without a file")
    finally:
        sys.argv = sys.argv[:1]


def walks_merge():
    day = 20000
    a = guide_facts.guide_records(account(recorded(cells={0: {"-25:-25": 1 + 256 + 65536 * day, "-25:-26": 0 + 256 + 65536 * day}})))
    b = guide_facts.guide_records(account(recorded(builds=("1.60.1.70000", BUILD),
                                                   cells={0: {"-25:-25": 16 + 256 + 65536 * (day + 1), "bad": 3,
                                                              "0:524288": 4 + 256, "-524288:0": 4 + 256, "0:524287": 2 ** 53,
                                                              "9" * 5000 + ":0": 4 + 256, "0:1": 2 ** 40 + 256 + 4,
                                                              "524287:-524287": 1 + 256},
                                                          1: {"5:5": 4 + 512 + 65536 * day}})))
    w = guide_facts.merge_walks([a, b])
    assert w == {0: {"-25:-25": 17, "-25:-26": 0, "524287:-524287": 1}, 1: {"5:5": 4}}, w
    assert guide_facts.merge_walks([b, a, b]) == w
    lua, _ = guide_facts.build(files({"1.60.1.1": quests({})}), {}, RACES, INPUTS, [a, b])
    assert '\twalks = {\n\t\t[0] = {["-25:-25"] = 17, ["-25:-26"] = 0, ["524287:-524287"] = 1},\n\t\t[1] = {["5:5"] = 4},\n\t},\n} end' in lua, lua[-200:]


MAPS = [{"UiMapID": "1429", "MapID": "0"}, {"UiMapID": "1411", "MapID": "1"}, {"UiMapID": "1500", "MapID": "0"},
        {"UiMapID": "1500", "MapID": "1"}]


def pts(*points):
    """A kept walk's pts from (x, y, chain) triples, as the saved file holds them."""
    return {i + 1: v for i, v in enumerate(v for p in points for v in p)}


def kept_walks():
    cont = guide_facts.zone_continents(MAPS)
    assert cont == {1429: 0, 1411: 1}, "a map on two continents is left out: %s" % cont
    paths = {1429: {"chain": 2, "pts": pts((5, 5, 1), (15, 5, 1), (25, 5, 1), (25, 25, 1),   # one cell, north, west
                                            (25, 75, 1),                                   # a jump: no step
                                            (205, 205, 2), (225, 205, 2),                   # another chain
                                            ("x", 5, 2), (245, 205, 2), (265, 205, 2),     # a damaged point ends the run
                                            (285, 205, 3))},                                # a new chain: no step
             1411: {"pts": pts((-5, -5, 1), (-25, -5, 1))},
             1500: {"pts": pts((0, 0, 1))}, 77: {"pts": pts((0, 0, 1))}}
    counts = {}
    w = guide_facts.merge_walks([], [paths], cont, counts)
    assert w == {0: {"0:0": 4, "1:0": 16, "1:1": 0, "1:3": 0, "10:10": 4, "11:10": 0, "12:10": 4, "13:10": 0, "14:10": 0},
                 1: {"-1:-1": 64, "-2:-1": 0}}, w
    assert counts == {"points": 12, "points dropped": 1, "zones left out": 2}, counts
    holes = {1429: {"pts": {1: 10, 2: 10, 3: 1, 5: 10, 6: 1, 7: 50, 8: 10, 9: 1, 10: 70, 11: 10, 12: 1,
                            13: 10 ** 400, 14: 10, 15: 1, 16: float("nan"), 17: 1, 18: 1, 19: 90, 20: 10, 21: 1,
                            301: 110, 302: 10, 303: 1, 10 ** 12: 130, 10 ** 12 + 1: 10, 10 ** 12 + 2: 1}}}
    counts = {}
    hw = guide_facts.merge_walks([], [holes], cont, counts)
    assert hw == {0: {"0:0": 0, "2:0": 4, "3:0": 0, "4:0": 0, "5:0": 0, "6:0": 0}}, \
        "a hole, a huge and a nan value each end the run, later points still count: %s" % hw
    assert counts == {"points": 6, "points dropped": 3}, "the hole's y and chain left count as a dropped point: %s" % counts
    edge = {1429: {"pts": {1: -guide_facts.FAR_YARDS + 1, 2: 0, 3: 1, 5: 10, 6: 1, 7: 50, 8: 10, 9: 1}}}
    counts = {}
    ew = guide_facts.merge_walks([], [edge], cont, counts)
    assert ew == {0: {"2:0": 0}}, "a cell at the range's edge and a triple with no x are dropped: %s" % ew
    assert counts == {"points": 1, "points dropped": 2}, counts
    assert guide_facts.merge_walks([], [paths, paths], cont) == w, "the same walks twice count once"
    assert guide_facts.records_revision([], [paths]) != guide_facts.records_revision([], [{}]), "the walks name the input"
    text = 'HaploBoxDB = { ["guidePaths"] = { [1429] = { ["pts"] = { 5, 5, 1, 15, 5, 1 } } } }'
    assert guide_facts.guide_paths(text) == {1429: {"pts": {1: 5, 2: 5, 3: 1, 4: 15, 5: 5, 6: 1}}}
    assert guide_facts.guide_paths("HaploBoxDB = {}") == {}
    lua, prov = guide_facts.build(files({"1.60.1.1": quests({})}), {}, RACES, INPUTS, [], [paths], MAPS)
    assert '\t\t[1] = {["-1:-1"] = 64, ["-2:-1"] = 0},' in lua, lua[-300:]
    assert json.loads(prov)["counts"]["walks"] == {"points": 12, "points dropped": 1, "zones left out": 2}


TESTS = [newest_field_wins, objectives_as_stated, race_masks, observations_stay_observations, positions,
         turn_ins_and_objective_places, objective_places_by_matching_goal, items_and_objects,
         repeat_build_same_bytes, fqdb_data_stops_the_build, pinned_bytes_only, saved_file_as_data,
         records_win_and_merge, recorded_evidence_kept, walks_merge, kept_walks]


def main():
    failed = 0
    for t in TESTS:
        try:
            t()
            print("ok   guide facts: " + t.__name__)
        except Exception as e:  # each failure printed with its test
            failed += 1
            print("FAIL guide facts: %s\n     %r" % (t.__name__, e))
    return failed


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
