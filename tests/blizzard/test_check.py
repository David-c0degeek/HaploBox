"""Self-test of tests/blizzard/check.py on small made-up sources (tests/run.py runs it)."""
import json
import pathlib
import shutil
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import check  # noqa: E402


def lua(text):
    return text.replace("\n" + " " * 8, "\n").strip() + "\n"


def defs_and_tokens():
    src = lua('''
        --[[ function Fake() end ]]
        local function hidden() end
        function A.B:Method(x)
            local s = "end"
            if x then return [[end]] end
            for i = 1, 2 do x = x + i end
        end
        Tbl = { inner = function() end, n = 1 }
        CONST = "text" -- trailing
        Assigned = function(y) return y end
        ''')
    defs = check.lua_defs(src)
    assert set(defs) == {"A.B.Method", "Tbl", "CONST", "Assigned"}, sorted(defs)
    s, e = defs["A.B.Method"][0]
    assert src[s:e].startswith("function A.B:Method") and src[s:e].endswith("end"), src[s:e]
    assert check.normalise_lua("x  =  1 -- note\n") == check.normalise_lua("x = 1")


def toc_and_xml(tmp):
    addon = tmp / "Interface" / "AddOns" / "Blizzard_Fake"
    (addon / "Mainline").mkdir(parents=True)
    (addon / "Camelot").mkdir()
    (addon / "Blizzard_Fake.toc").write_text(lua('''
        ## Title: Fake
        [Family]\\Fake.xml
        [Game]\\Game.lua [AllowLoadGameType camelot]
        Classic.lua [AllowLoadGameType vanilla]
        Spaced.lua [AllowLoadGameType vanilla tbc mainline]
        SpacedNot.lua [ExcludeLoadGameType wrath camelot]
        NotCamelot.lua [ExcludeLoadGameType camelot]
        Shared.lua [AllowLoadEnvironment Global]
        '''), encoding="utf-8")
    (addon / "Mainline" / "Fake.xml").write_text(lua('''
        <Ui>
            <Script file="Fake.lua"/>
            <Frame name="FakeFrame" mixin="FakeMixin">
                <Frames><Button name="$parentToT"/></Frames>
            </Frame>
            <Frame name="FakeTemplate" virtual="true"/>
            <Button name="FakeWidget" intrinsic="true"/>
        </Ui>
        '''), encoding="utf-8")
    (addon / "Mainline" / "Fake.lua").write_text(lua('''
        FakeMixin = {}
        function FakeMixin:Update(a) return a end
        function FakeGlobal() return 1 end
        '''), encoding="utf-8")
    for name in ("Game.lua", "Classic.lua", "Spaced.lua", "SpacedNot.lua", "NotCamelot.lua", "Shared.lua"):
        (addon / name if name != "Game.lua" else addon / "Camelot" / name).write_text("-- " + name + "\n", encoding="utf-8")
    loaded = sorted(p.name for p in check.loaded_files(tmp))
    assert loaded == ["Fake.lua", "Fake.xml", "Game.lua", "Shared.lua", "Spaced.lua"], loaded
    names = {n: k for el, n in check.xml_elements(addon / "Mainline" / "Fake.xml")
             for k in ["template" if el.get("virtual") == "true" else "frame"]}
    assert names == {"FakeFrame": "frame", "FakeFrameToT": "frame", "FakeTemplate": "template"}, names
    return addon


def scan(text, names):
    tmp = pathlib.Path(tempfile.mkdtemp())
    try:
        p = tmp / "Ours.lua"
        p.write_text(lua(text), encoding="utf-8")
        return check.scan_lua(p, names)
    finally:
        shutil.rmtree(tmp)


def untagged(text, names):
    touches, covered = scan(text, names)
    return sorted({ln for ln, _ in touches if not covered.get(ln)})


def touch_rules():
    names = {"WorldMapFrame": "frame", "QuestFrame": "frame", "PartyFrame": "frame", "UIParent": "frame",
             "GameTooltip": "frame", "MapCanvasPinMixin": "mixin"}
    # caught: hooks, lookups through _G, shared helpers, a frame changed or taken, a mixin
    assert untagged('''
        hooksecurefunc("Fake", f)
        local w = rawget(_G, "WorldMapFrame")
        Kit.HideBlizzard(QuestFrame)
        _G[name]:Hide()
        Kit.ParkBlizzard(_G.PartyFrame, want)
        PartyFrame:SetParent(hidden)
        local pool = PartyFrame.PartyMemberFramePool
        Mixin(b, MapCanvasPinMixin)
        local LIST = { "QuestFrame" }
        local b = CreateFrame("Button", nil, UIParent, "SecureActionButtonTemplate")
        local c = CreateFrame("Frame", nil, UIParent, "BackdropTemplate, SecureActionButtonTemplate")
        ''', dict(names, SecureActionButtonTemplate="template")) == [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
    # not touch points: our hooks and globals, other addons, writes, reads, anchors, exempt frames
    assert untagged('''
        hooksecurefunc(HB, "LayoutPartyFrame", f)
        local mine = _G.HaploBoxFrame
        local lib = rawget(_G, "LibQuestieDB")
        _G["BINDING_NAME_X"] = "text"
        if PartyFrame and PartyFrame:IsShown() then end
        f:SetPoint("TOP", QuestFrame, "BOTTOM")
        GameTooltip:Hide()
        local p = UIParent
        local e = { title = "QuestFrame" }
        local t = { QuestFrame = true }
        ''', names) == []
    # a tag covers its line, or alone on its line the next statement and the blocks it opens
    assert untagged('''
        hooksecurefunc("A", f)  -- blizzard: a
        -- blizzard: b
        local function take()
            PartyFrame:SetParent(hidden)
            hooksecurefunc("B", f)
        end
        -- blizzard: c
        for _, fn in ipairs({ "OpenAllBags",
            "CloseAllBags" }) do
            if _G[fn] then hooksecurefunc(fn, f) end
        end
        hooksecurefunc("C", f)
        ''', names) == [12]


def coverage_problems():
    tmp = pathlib.Path(tempfile.mkdtemp())
    try:
        p = tmp / "Ours.lua"
        p.write_text(lua('''
            hooksecurefunc("A", f)  -- blizzard: known, unknown
            hooksecurefunc("B", f)
            hooksecurefunc(frame, "Show", f)  -- blizzard: known
            hooksecurefunc(frame, "Update", f)  -- blizzard: known
            '''), encoding="utf-8")
        x = tmp / "Ours.xml"
        x.write_text(lua('''
            <Ui>
            <Frame name="P" mixin="MapCanvasPinMixin, OursMixin"/>
            <Frame name='Q' inherits = 'FakeTemplate, OursTemplate'/>
            <Frame name="R"
                inherits="FakeTemplate"/>
            <!-- blizzard: known -->
            <Frame name="S" mixin = 'MapCanvasPinMixin'/>
            </Ui>
            '''), encoding="utf-8")
        contracts = {"known": {"why": "w", "symbols": ["A"], "called": ["A"]}, "idle": {"why": "w", "symbols": ["B"]},
                     "bare": {"why": "w"}}
        problems = check.coverage({"MapCanvasPinMixin": "mixin", "FakeTemplate": "template"}, contracts, [p, x])
        want = ["Ours.lua: tag names no contract: unknown", "Ours.lua:2: untagged Blizzard touch point (hooksecurefunc)",
                "Ours.lua:2: hook of B is not listed under called", "Ours.lua:4: hook of Update is not listed under called",
                "Ours.xml:2: untagged Blizzard touch point (game mixin MapCanvasPinMixin)",
                "Ours.xml:3: untagged Blizzard touch point (game template FakeTemplate)",
                "Ours.xml:4: untagged Blizzard touch point (game template FakeTemplate)",
                "contract bare: no line of ours carries its tag", "contract idle: no line of ours carries its tag",
                "contract bare: needs why and at least one symbol"]
        assert problems == want, problems
    finally:
        shutil.rmtree(tmp)


def patch_day():
    """A pin, then a new source where a pinned method changed, a pinned frame is gone and
    names our code only uses (a template, a function) were renamed or removed."""
    tmp = pathlib.Path(tempfile.mkdtemp())
    saved = (check.CONTRACTS, check.PINS, check.PINNED, check.NAMES, check.addon_files, check.read_globals)
    ours = tmp / "Ours.lua"
    ours.write_text(lua('''
        local b = CreateFrame("Button", nil, UIParent, "FakeTemplate")  -- blizzard: fake
        FakeGlobal()  -- blizzard: engine
        '''), encoding="utf-8")
    ours_xml = tmp / "Ours.xml"
    ours_xml.write_text(lua('''
        <Ui>
        <!-- blizzard: fake -->
        <Frame name="OursFrame"
            inherits = 'FakeTemplate'/>
        </Ui>
        '''), encoding="utf-8")
    calls = tmp / "Calls.lua"
    calls.write_text("a()  -- blizzard: manual\nb()  -- blizzard: manual\n", encoding="utf-8")
    check.addon_files = lambda: [ours, ours_xml, calls]
    check.read_globals = lambda: ["FakeGlobal"]
    out = []
    check.print = lambda *a: out.append(" ".join(str(x) for x in a))
    try:
        ui = tmp / "ui"
        addon = toc_and_xml(ui)
        (addon / "Blizzard_APIDocumentationGenerated").mkdir()
        (ui / "version.txt").write_text("1.0.0.1\n", encoding="utf-8")
        check.CONTRACTS, check.PINS, check.PINNED, check.NAMES = (tmp / "contracts.json", tmp / "pins.json",
                                                                  tmp / "pinned.txt", tmp / "names.txt")
        fake_lua = addon / "Mainline" / "Fake.lua"
        fake_lua.write_text(fake_lua.read_text(encoding="utf-8") + "function FakeMixin:Detach() self:Update(1) end\n", encoding="utf-8")
        check.CONTRACTS.write_text(json.dumps({"contracts": {"fake": {
            "why": "w", "symbols": ["FakeMixin:Update", "FakeFrame"], "unchecked": ["FAKE_STRING"],
            "uncalled": ["FakeMixin:Detach"], "called": ["FakeMixin:Update"]}}}), encoding="utf-8")
        assert check.patch_check(ui, update=True) == 0
        sites = check.contract_lines()
        assert sites.get("engine") == ["Ours.lua:2"], sites
        assert sites.get("manual") == ["Calls.lua:1", "Calls.lua:2"], sites
        assert check.patch_check(ui, update=False) == 0
        pins = json.loads(check.PINS.read_text(encoding="utf-8"))["symbols"]
        assert {"FakeTemplate", "FakeGlobal", "FakeFrame", "FakeMixin:Update"} <= set(pins), sorted(pins)
        out.clear()
        game = addon / "Camelot" / "Game.lua"
        game.write_text("-- FakeFrame:Detach()\nfunction Other:Detach() end\nlocal x = 1\nFakeFrame:Detach()\n", encoding="utf-8")
        assert check.patch_check(ui, update=False) == 1
        text = "\n".join(out)
        assert "CALLED FakeMixin:Detach (contract fake)" in text and "at: Interface/AddOns/Blizzard_Fake/Camelot/Game.lua:4\n" in text, text
        assert check.patch_check(ui, update=True) == 1 and "uncalled: FakeMixin:Detach" in "\n".join(out)
        game.write_text("-- Game.lua\n", encoding="utf-8")
        # the only call of a hooked method goes: the hook would never run
        with_caller = fake_lua.read_text(encoding="utf-8")
        fake_lua.write_text(with_caller.replace("self:Update(1)", "self:Hide()"), encoding="utf-8")
        out.clear()
        assert check.patch_check(ui, update=True) == 1
        text = "\n".join(out)
        assert "NOT CALLED FakeMixin:Update (contract fake)" in text and "called: FakeMixin:Update" in text, text
        fake_xml = addon / "Mainline" / "Fake.xml"
        plain = fake_xml.read_text(encoding="utf-8")
        fake_xml.write_text(plain.replace('<Frame name="FakeTemplate" virtual="true"/>', lua('''
            <Frame name="FakeTemplate" virtual="true">
                    <Scripts>
                        <OnShow function="FakeGlobal"/>
                        <OnLoad>
                            self:Update(1)
                            -- self:Detach()
                            FakeFrame:Detach()
                        </OnLoad>
                        <OnHide method="Detach"/>
                    </Scripts>
                </Frame>''').strip()), encoding="utf-8")
        lines = fake_xml.read_text(encoding="utf-8").splitlines()
        at = [i + 1 for i, s in enumerate(lines) if "FakeFrame:Detach()" in s or 'method="Detach"' in s]
        out.clear()
        assert check.patch_check(ui, update=True) == 1
        text = "\n".join(out)
        assert "at: Interface/AddOns/Blizzard_Fake/Mainline/Fake.xml:%d, Interface/AddOns/Blizzard_Fake/Mainline/Fake.xml:%d\n" % tuple(at) in text, (at, text)
        assert "uncalled: FakeMixin:Detach" in text, text
        assert "NOT CALLED" not in text, "an inline XML script call counts"
        assert check.Source(ui).calls("FakeGlobal") == ["Interface/AddOns/Blizzard_Fake/Mainline/Fake.xml:%d" % (at[0] - 4)]
        fake_xml.write_text(plain, encoding="utf-8")
        fake_lua.write_text(with_caller, encoding="utf-8")
        out.clear()
        fake_lua.write_text(fake_lua.read_text(encoding="utf-8").replace("return a end", "return a + 1 end"), encoding="utf-8")
        fake_xml.write_text(fake_xml.read_text(encoding="utf-8").replace('name="FakeFrame"', 'name="Renamed"')
                            .replace('name="FakeTemplate"', 'name="NewTemplate"'), encoding="utf-8")
        fake_lua.write_text(fake_lua.read_text(encoding="utf-8").replace("function FakeGlobal()", "function NewGlobal()"),
                            encoding="utf-8")
        (ui / "version.txt").write_text("1.0.0.2\n", encoding="utf-8")
        assert check.patch_check(ui, update=False) == 1
        text = "\n".join(out)
        assert "pinned build 1.0.0.1, UI source 1.0.0.2" in text, text
        assert "MISSING FakeFrame (contract fake)" in text, text
        assert "CHANGED FakeMixin:Update (contract fake)" in text and "+function FakeMixin:Update(a) return a + 1 end" in text, text
        assert "fake: FAKE_STRING" in text, text
        assert "MISSING FakeTemplate: not defined by the new source\n  ours: Ours.lua:1, Ours.xml:3" in text, text
        assert "MISSING FakeGlobal: not defined by the new source\n  ours: Ours.lua:2" in text, text
        assert "GONE global FakeGlobal" in text, text
        assert check.patch_check(ui, update=True) == 1, "a live dependency the source dropped is not re-pinned away"
        assert "FakeTemplate" in json.loads(check.PINS.read_text(encoding="utf-8"))["symbols"]
        # our code stops using them: no longer reported; only the contract's frame holds the re-pin
        ours.write_text("local b = 1\n", encoding="utf-8")
        ours_xml.write_text("<Ui/>\n", encoding="utf-8")
        out.clear()
        assert check.patch_check(ui, update=True) == 1
        text = "\n".join(out)
        assert "MISSING FakeTemplate" not in text and "MISSING FakeGlobal" not in text, text
        assert "the source does not define: FakeFrame" in text, text
        check.write_pinned({"sample": "first \n\t\nlast\n"})
        assert check.read_pinned()["sample"] == "first\n\nlast"
    finally:
        del check.print
        check.CONTRACTS, check.PINS, check.PINNED, check.NAMES, check.addon_files, check.read_globals = saved
        shutil.rmtree(tmp)


def widget_methods():
    """Widget methods our code calls (x:M(), x.M as a value, a string of the name) are pinned as
    "method M" with every documented class; a method the docs drop is MISSING and kept on --update."""
    tmp = pathlib.Path(tempfile.mkdtemp())
    saved = (check.CONTRACTS, check.PINS, check.PINNED, check.NAMES, check.addon_files, check.read_globals)
    ours = tmp / "Ours.lua"
    ours.write_text(lua('''
        local b = CreateFrame("Button")
        b:HasFake()
        local value = b.ReadFake
        local by = "StringFake"
        HB.Call(b[by], b)
        '''), encoding="utf-8")
    check.addon_files = lambda: [ours]
    check.read_globals = lambda: []
    out = []
    check.print = lambda *a: out.append(" ".join(str(x) for x in a))

    def docs(widget, other):
        (api / "FakeWidgetAPIDocumentation.lua").write_text(lua('''
            APIDocumentation:AddDocumentationTable({ Name = "FakeWidgetAPI", Type = "ScriptObject", Functions = {
            %s } })
            APIDocumentation:AddDocumentationTable({ Name = "FakeOtherAPI", Type = "ScriptObject", Functions = {
            %s } })
            APIDocumentation:AddDocumentationTable({ Name = "FakeGlobals", Type = "System", Functions = {
                { Name = "HasFake", Type = "Function", Arguments = { { Name = "unit", Type = "string" } } },
            } })
            ''' % (widget, other)), encoding="utf-8")

    try:
        ui = tmp / "ui"
        toc_and_xml(ui)
        api = ui / "Interface" / "AddOns" / "Blizzard_APIDocumentationGenerated"
        api.mkdir()
        (ui / "version.txt").write_text("1.0.0.1\n", encoding="utf-8")
        check.CONTRACTS, check.PINS, check.PINNED, check.NAMES = (tmp / "contracts.json", tmp / "pins.json",
                                                                  tmp / "pinned.txt", tmp / "names.txt")
        check.CONTRACTS.write_text(json.dumps({"contracts": {}}), encoding="utf-8")
        every = ('{ Name = "HasFake", Type = "Function" }, { Name = "ReadFake", Type = "Function" }, '
                 '{ Name = "StringFake", Type = "Function" }, { Name = "NeverFake", Type = "Function" },')
        docs(every, '{ Name = "HasFake", Type = "Function", Arguments = { { Name = "x", Type = "number" } } },')
        src = check.Source(ui)
        assert "HasFake" in src.api and "method HasFake" in src.api, "global and method kept apart"
        assert src.api["method HasFake"].startswith("FakeOtherAPI: ") and "\nFakeWidgetAPI: " in src.api["method HasFake"]
        assert check.patch_check(ui, update=True) == 0, "\n".join(out)
        pins = json.loads(check.PINS.read_text(encoding="utf-8"))["symbols"]
        assert {"method HasFake", "method ReadFake", "method StringFake"} <= set(pins), sorted(pins)
        assert "method NeverFake" not in pins and "HasFake" not in pins, sorted(pins)
        # a class drops its variant: the method's pin changes
        docs(every, "")
        (ui / "version.txt").write_text("1.0.0.2\n", encoding="utf-8")
        out.clear()
        assert check.patch_check(ui, update=False) == 1
        assert "CHANGED method HasFake" in "\n".join(out), out
        # the string-only method and a called one leave the docs: reported, and kept by --update
        docs('{ Name = "ReadFake", Type = "Function" },', "")
        out.clear()
        assert check.patch_check(ui, update=False) == 1
        text = "\n".join(out)
        assert "MISSING method StringFake: not defined by the new source\n  ours: Ours.lua:4" in text, text
        assert "MISSING method HasFake: not defined by the new source\n  ours: Ours.lua:2" in text, text
        assert check.patch_check(ui, update=True) == 1
        pins = json.loads(check.PINS.read_text(encoding="utf-8"))["symbols"]
        assert {"method HasFake", "method StringFake"} <= set(pins), sorted(pins)
    finally:
        check.CONTRACTS, check.PINS, check.PINNED, check.NAMES, check.addon_files, check.read_globals = saved
        del check.print
        shutil.rmtree(tmp, ignore_errors=True)


TESTS = [defs_and_tokens, touch_rules, coverage_problems, patch_day, widget_methods]


def main():
    failed = 0
    for t in TESTS:
        try:
            t()
            print("ok   blizzard check: " + t.__name__)
        except Exception as e:  # each failure printed with its test
            failed += 1
            print("FAIL blizzard check: %s\n     %r" % (t.__name__, e))
    return failed


if __name__ == "__main__":
    sys.exit(1 if main() else 0)
