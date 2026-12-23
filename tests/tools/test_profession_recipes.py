"""Self-test of tools/profession_recipes.py on small made-up rows (tests/run.py runs it)."""
import pathlib
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "tools"))
import profession_recipes as recipes  # noqa: E402
from lupa import lua51  # noqa: E402

RANKS = """
    { spell = 1, skill = 50, source = { "trainer" }, cost = 500, rank = "Journeyman", level = 10 },
    { spell = 2, skill = 125, source = { "vendor" }, rank = "Expert", level = 20, teach = 160, vendors = {
        { npc = 70, area = 12, faction = "Alliance" }, { npc = 71, area = 13 } } },
    { spell = 3, skill = 225, source = { "quest" }, rank = "Artisan", level = 35, quests = { { id = 900, faction = "Horde" } } },"""


def read(rows):
    with tempfile.TemporaryDirectory() as d:
        path = pathlib.Path(d) / "Tailoring.lua"
        path.write_text("local _, ns = ...\nns.Recipes[197] = {%s%s\n}\n" % (RANKS, rows), encoding="utf-8")
        return recipes.read(path)


def built(rows):
    line, data = read(rows)
    rt = lua51.LuaRuntime(unpack_returned_tuples=True)
    rt.execute("HaploBox = {}")
    rt.execute(recipes.build({line: data}, "abc"))
    return rt.eval("HaploBox.PROFESSIONS[197]")


def flat(t):
    return list(t.values())


def ranks_keep_their_way_per_faction():
    r = flat(built("").ranks)
    assert (r[0].skill, r[0].cap, r[0].level, r[0].cost) == (50, 150, 10, 500)
    assert r[1]["item"] == 160
    assert flat(r[1].vendors.Alliance) == [70, 71] and flat(r[1].vendors.Horde) == [71]
    assert r[2].quests.Alliance is None and flat(r[2].quests.Horde) == [900]


def only_ungated_recipes_are_offered():
    t = built("""
    { spell = 10, skill = 1, source = { "trainer" }, cost = 5 },
    { spell = 11, skill = 2, source = { "vendor" }, bound = false, vendors = { { npc = 80 } } }, -- a comment
    { spell = 12, skill = 3, source = { "vendor" }, bound = true, vendors = { { npc = 80 } } },
    { spell = 13, skill = 4, source = { "vendor" }, bound = false, reputation = { id = 1, standing = 5 }, vendors = { { npc = 80 } } },
    { spell = 14, skill = 5, source = { "drop" } },
    { spell = 15, skill = 6, source = { "trainer" }, cost = 5, side = "Horde" },
    { spell = 16, skill = 7 },
    { spell = 17, skill = 8, creates = 279960, source = { "trainer" }, cost = 5 },""")
    assert flat(t.trainer) == [10, 1, 5]
    assert [v[1] for v in flat(t.vendor)] == [11]
    assert flat(t.other) == [12, 3, 13, 4, 14, 5, 15, 6, 16, 7], "the family item is nowhere"


def an_unknown_field_stops_it():
    try:
        read("\n    { spell = 10, skill = 1, guildOnly = true },")
    except SystemExit:
        return
    raise AssertionError("not stopped")


def main():
    bad = 0
    for check in (ranks_keep_their_way_per_faction, only_ungated_recipes_are_offered, an_unknown_field_stops_it):
        try:
            check()
            print("ok   profession recipes: " + check.__name__)
        except Exception as e:
            print("FAIL profession recipes: %s: %r" % (check.__name__, e))
            bad += 1
    return bad
