"""Run the HaploBox checks outside the game.

Usage: python tests/run.py [name] [--gate]
  name    run only the behaviour tests of the files whose name contains it (a partial run:
          no lint, no other stage)
  --gate  the full run, failing also while a temporary probe (PROBES) is still in the code;
          not with a name
Needs Python 3 and lupa (pip install lupa), which embeds a real Lua 5.1, the
dialect WoW clients run. Six stages; behaviour runs only when the first five pass:
  0. Lint: luacheck (settings in .luacheckrc) over every Lua file in the TOC and
     every Lua file under tests/; any warning fails. luacheck is found through the LUACHECK variable, then PATH,
     then %LOCALAPPDATA%/Programs/luacheck/luacheck.exe. ruff (its default rules, on PATH) over the
     Python files under tests/, tools/ and docs/; any finding fails. Set HAPLOBOX_SKIP_LINT=1
     to skip both (the skip is printed).
  1. Syntax: every Lua file in the TOC must compile under Lua 5.1, and every
     key binding in Bindings.xml must compile, call an existing function and
     have a name for the keybinding menu. Shipped files may only define test
     hooks (HB.Test.Name = ... or function HB.Test.Name(...)), never read them.
  1b. Media, secrets and probes: every path into the addon's own folder that a Lua file names
     exists; no call the pinned client documentation flags as answering secret values is
     itself a condition (secret_misuse says what that covers); no file has more or fewer
     raw pcall calls than its number in tests/raw-pcall.json, nor more or fewer typed
     colours or controls of its own than its numbers in tests/look-rules.json (look_rules says
     what is counted); the temporary probes still in the code are listed (--gate fails on them).
  2. Blizzard touch points: each is tagged with a contract (tests/blizzard/check.py,
     whose own self-test runs first); the patch check against a new UI source is run by
     hand (docs/code-rules.md, "Blizzard touch points").
  3. Wire: the message formats of other addons HaploBox speaks are pinned (tests/wire/).
  3b. Tools: the self-tests of the build scripts under tools/ (tests/tools/).
  4. Behaviour: each test in tests/test_*.lua runs in a fresh Lua state with the
     WoW API stubs from tests/stubs.lua and the addon loaded as the game loads it; an
     error that reaches the game's error handler fails the test too. What the stubs do
     not model is listed at the top of tests/stubs.lua.
This checks logic only. Drawing, taint and real server behaviour need the game.
"""
import functools
import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

from lupa import lua51

ROOT = pathlib.Path(__file__).resolve().parent.parent
TESTS = pathlib.Path(__file__).resolve().parent


def addon_files():
    lines = (ROOT / "HaploBox.toc").read_text(encoding="utf-8").splitlines()
    files = [ROOT / ln.strip() for ln in lines if ln.strip().endswith(".lua")]
    if not files:
        sys.exit("HaploBox.toc lists no Lua file: nothing to check")
    return files


def rel(path):
    """A file's name as the TOC lists it, folder included, so files of one name in two folders stay apart."""
    return path.relative_to(ROOT).as_posix()


@functools.lru_cache(maxsize=None)
def compiled(path):
    """A Lua file as Lua 5.1 bytecode, compiled once for every test state; the dump keeps its
    chunk name and line numbers for error messages. A file that does not compile raises."""
    lua = lua51.LuaRuntime(encoding=None)
    dump = lua.eval(b"function(s, n) local f, e = loadstring(s, n) if not f then error(e, 0) end return string.dump(f) end")
    return dump(path.read_bytes(), ("@" + rel(path)).encode("utf-8"))


def load(lua, path, *args):
    loader = lua.eval("function(s) return assert(loadstring(s)) end")
    return loader(compiled(path))(*args)


@functools.lru_cache(maxsize=None)
def game_methods():
    """The widget methods the game has that HaploBox calls ("method" keys in the pins):
    name -> True when the API documentation marks it protected (IsProtectedFunction)."""
    pins = json.loads((TESTS / "blizzard" / "pins.json").read_text(encoding="utf-8"))["symbols"]
    parts = re.split(r"^=== (.+) ===$", (TESTS / "blizzard" / "pinned.txt").read_text(encoding="utf-8"), flags=re.M)
    texts = dict(zip(parts[1::2], parts[2::2]))
    return {k[len("method "):]: "IsProtectedFunction=true" in texts.get(k, "")
            for k in pins if k.startswith("method ")}


@functools.lru_cache(maxsize=None)
def hooked_functions():
    """The game's global functions our hooks hook ("called" in the contracts)."""
    contracts = json.loads((TESTS / "blizzard" / "contracts.json").read_text(encoding="utf-8"))["contracts"]
    return sorted({n for c in contracts.values() for n in c.get("called", []) if re.fullmatch(r"\w+", n)})


def stubbed():
    """A Lua 5.1 state with the stubs loaded; they take the game's widget methods from GAME_METHODS
    and the global functions our hooks hook from HOOKED_FUNCTIONS."""
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().GAME_METHODS = lua.table_from(game_methods())
    lua.globals().HOOKED_FUNCTIONS = lua.table_from(hooked_functions())
    load(lua, TESTS / "stubs.lua")
    return lua


def find_luacheck():
    found = os.environ.get("LUACHECK") or shutil.which("luacheck")
    if found:
        return found
    local = os.environ.get("LOCALAPPDATA")
    default = pathlib.Path(local, "Programs", "luacheck", "luacheck.exe") if local else None
    return str(default) if default and default.exists() else None


def lint():
    if os.environ.get("HAPLOBOX_SKIP_LINT"):
        print("SKIP lint: HAPLOBOX_SKIP_LINT is set")
        return 0
    exe = find_luacheck()
    if not exe:
        print("FAIL lint: luacheck not found. Install luacheck 1.2.0 "
              "(https://github.com/lunarmodules/luacheck/releases) and put it on PATH or in LUACHECK, "
              "or set HAPLOBOX_SKIP_LINT=1 to skip")
        return 1
    tests = sorted((ROOT / "tests").rglob("*.lua"))
    files = [str(p.relative_to(ROOT)) for p in addon_files() + tests]
    try:
        run = subprocess.run([exe, "--config", str(ROOT / ".luacheckrc"), "--codes", "--no-color",
                              "--formatter", "plain", "--", *files],
                             cwd=ROOT, capture_output=True, text=True)
    except OSError as e:
        print("FAIL lint: cannot run luacheck at " + exe + ": " + str(e)
              + ". Fix LUACHECK or PATH, or set HAPLOBOX_SKIP_LINT=1 to skip")
        return 1
    warnings = [ln for ln in run.stdout.splitlines() if ln.strip()]
    for ln in warnings:
        print("FAIL lint " + ln)
    if run.stderr.strip():
        print("lint stderr: " + run.stderr.strip())
    if run.returncode != 0 and not warnings:
        print("FAIL lint: luacheck exited with " + str(run.returncode) + " and no warnings")
        return 1
    print("ok   lint: %d files, %d warnings" % (len(files), len(warnings)))
    return len(warnings)


def python_lint():
    """ruff, with its default rules, over the Python tooling."""
    if os.environ.get("HAPLOBOX_SKIP_LINT"):
        return 0
    exe = shutil.which("ruff")
    if not exe:
        print("FAIL lint: ruff not found. Install it (pip install ruff) and put it on PATH, "
              "or set HAPLOBOX_SKIP_LINT=1 to skip")
        return 1
    files = sorted(str(p.relative_to(ROOT)) for d in ("tests", "tools", "docs") for p in (ROOT / d).rglob("*.py"))
    run = subprocess.run([exe, "check", "--no-cache", "--output-format", "concise", *files],
                         cwd=ROOT, capture_output=True, text=True)
    findings = [ln for ln in run.stdout.splitlines() if re.match(r"\S+\.py:\d+", ln)]
    for ln in findings:
        print("FAIL lint " + ln)
    if run.returncode != 0 and not findings:
        print("FAIL lint: ruff exited with %d: %s" % (run.returncode, (run.stderr or run.stdout).strip()))
        return 1
    print("ok   lint: %d Python files (ruff), %d findings" % (len(files), len(findings)))
    return len(findings)


def syntax():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    loader = lua.eval("function(s, n) local _, e = loadstring(s, n) return e end")
    bad = 0
    for path in addon_files():
        err = loader(path.read_text(encoding="utf-8"), "@" + rel(path))
        print(("ok   " if err is None else "FAIL ") + rel(path) + ("" if err is None else ": " + err))
        bad += err is not None
    return bad + bindings() + test_hooks()


HOOK = r"(?:HB|HaploBox)\s*\.\s*Test"
TEST_HOOK = re.compile(r"\b" + HOOK + r"\b")
TEST_HOOK_DEFINED = re.compile(HOOK + r"\s*\.\s*\w+\s*=(?!=)")


def hook_misuse(name, text):
    """Lines of one file that use HB.Test other than to define a hook; each use is checked on its own."""
    bad = []
    for no, line in enumerate(text.splitlines(), 1):
        for m in TEST_HOOK.finditer(line):
            rest, before = line[m.start():], line[:m.start()]
            table = name == "Core.lua" and re.match(HOOK + r"\s*=\s*\{\s*\}", rest)
            defined = TEST_HOOK_DEFINED.match(rest) or (
                re.search(r"\bfunction\s+$", before) and re.match(HOOK + r"\s*\.\s*\w+\s*\(", rest))
            if not (table or defined):
                bad.append("%s:%d: %s" % (name, no, line.strip()))
    return bad


def test_hooks():
    bad = [b for p in addon_files() for b in hook_misuse(rel(p), p.read_text(encoding="utf-8"))]
    for b in bad:
        print("FAIL test hook read in shipped code " + b)
    if not bad:
        print("ok   test hooks: shipped files only define them")
    return len(bad)


def bindings():
    lua = stubbed()
    for path in addon_files():
        load(lua, path, "HaploBox")
    # loaded and logged in with the default settings, so the click targets the modules make exist
    lua.execute('fire("ADDON_LOADED", "HaploBox") fire("PLAYER_LOGIN")')
    compile_error = lua.eval("function(s) local _, e = loadstring(s) return e end")
    exists = lua.eval("""function(path)
        local v = HaploBox
        for k in path:gmatch("[^.]+") do
            if type(v) ~= "table" then return false end
            v = v[k]
        end
        return type(v) == "function"
    end""")
    frame = lua.eval("function(name) return type(_G[name]) == 'table' end")
    defined = lua.eval("function(name) return type(_G[name]) == 'string' end")
    bad = 0
    for b in ET.parse(ROOT / "Bindings.xml").getroot().iter("Binding"):
        name, body = b.get("name"), (b.text or "").strip()
        problems = []
        if compile_error(body):
            problems.append("does not compile")
        calls = re.findall(r"HaploBox((?:\.\w+)+)\(", body)
        for path in calls:
            if not exists(path[1:]):
                problems.append("HaploBox" + path + " missing")
        click = re.fullmatch(r"CLICK (\w+):\w+", name)
        if click and not frame(click.group(1)):
            problems.append("no frame " + click.group(1))
        if not click and not calls:
            problems.append("calls nothing HaploBox has")
        if TEST_HOOK.search(body):
            problems.append("uses a test hook")
        if not defined("BINDING_NAME_" + name):
            problems.append("no BINDING_NAME_" + name)
        print(("ok   " if not problems else "FAIL ") + "binding " + name + ("" if not problems else ": " + ", ".join(problems)))
        bad += bool(problems)
    return bad


def fresh(test_file):
    lua = stubbed()
    for path in addon_files():
        load(lua, path, "HaploBox")
    # reloadUI() (helpers.lua) runs every file again, as after /reload
    src = {rel(p): compiled(p) for p in addon_files()}
    lua.globals().ADDON_SOURCE = lua.table_from(src)
    lua.globals().ADDON_FILES = lua.table_from([rel(p) for p in addon_files()])
    # saved files as the game wrote them (tests/fixtures/savedvariables/README.md)
    fixtures = {p.stem: p.read_text(encoding="utf-8") for p in (TESTS / "fixtures" / "savedvariables").glob("*.lua")}
    lua.globals().FIXTURES = lua.table_from(fixtures)
    load(lua, TESTS / "helpers.lua")
    load(lua, test_file)
    return lua


def behaviour(name=""):
    failed = total = 0
    files = sorted(p for p in TESTS.glob("test_*.lua") if name in p.stem)
    if not files:
        print("FAIL behaviour: no tests/test_*.lua" + (" with %s in its name" % name if name else ""))
        return 1
    for test_file in files:
        names = list(fresh(test_file).eval("TEST_NAMES").values())
        if not names:
            print("FAIL " + test_file.stem + ": holds no test")
            failed += 1
        for i, name in enumerate(names, 1):
            total += 1
            lua = fresh(test_file)
            err = lua.eval("runTest")(i)
            ok = err is False
            print(("ok   " if ok else "FAIL ") + test_file.stem + ": " + name + ("" if ok else "\n     " + str(err)))
            failed += not ok
    print("%d of %d behaviour tests passed" % (total - failed, total))
    return failed


# Another addon whose message format HaploBox speaks: its pinned copy (tests/wire/<name>.md,
# a "sha256:" line) against the installed one, when that is on this machine.
ADDONS = pathlib.Path(os.environ.get("HAPLOBOX_ADDONS",
                                     "C:/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns"))
WIRE = {"spyguildkos": "SpyGuildKOS/SpyGuildKOS.lua"}


def wire():
    import hashlib
    bad = 0
    for name, rel in WIRE.items():
        pinned = re.search(r"^sha256: ([0-9a-f]{64})$", (TESTS / "wire" / (name + ".md")).read_text(encoding="utf-8"), re.M)
        installed = ADDONS / rel
        if not pinned:
            print("FAIL wire %s: tests/wire/%s.md has no sha256: line" % (name, name))
            bad += 1
        elif not installed.exists():
            print("SKIP wire %s: %s is not installed here" % (name, rel))
        elif hashlib.sha256(installed.read_bytes()).hexdigest() != pinned.group(1):
            print("FAIL wire %s: the installed %s changed; read its format again (tests/wire/%s.md)" % (name, rel, name))
            bad += 1
        else:
            print("ok   wire %s" % name)
    return bad


# Temporary diagnostic code that must be gone before a release: what it is, the file, and a
# line of it. A normal run lists the ones still present; --gate fails on them.
PROBES = [
    ("the bag click probe", "Bags.lua", "local function probeSlot("),
    ("/hb cpu", "Core.lua", "local function cpuStart("),
    ("/hb recorder probe", "GuideRecorder.lua", 'rest == "probe"'),
    ("/hb rares probe", "Rares.lua", "/hb rares probe"),
]


def probes(gate):
    present = [what for what, name, text in PROBES
               if (ROOT / name).exists() and text in (ROOT / name).read_text(encoding="utf-8")]
    if not present:
        print("ok   probes: none left")
        return 0
    print(("FAIL" if gate else "note") + " probes still in the code: " + ", ".join(present))
    return len(present) if gate else 0


OWN = r'Interface\\\\AddOns\\\\HaploBox\\\\'
MEDIA_PATH = re.compile(r'"' + OWN + r'([^"]*)"(\s*\.\.)?')
MEDIA_DIR = re.compile(r'^local (\w+) = "' + OWN + r'([^"]*\\\\)"', re.M)


def media():
    """Every path into the addon's own folder that a Lua file names as text exists. A whole
    name is a file, with or without a texture's extension; a folder is a text that ends in a
    separator; a text the code goes on joining (..) only has to start a file's name. A text
    joined to a local that holds a folder is checked the same way. Names built from values
    are checked as far as their text goes."""
    real = {p.relative_to(ROOT).as_posix() for d in ("Media", "Sounds") for p in (ROOT / d).rglob("*") if p.is_file()}

    def exists(want, joined):
        if joined or want.endswith("/"):
            return any(r.startswith(want) for r in real)
        return any(want + ext in real for ext in ("", ".tga", ".blp"))

    bad = n = 0
    for path in addon_files():
        text = path.read_text(encoding="utf-8")
        dirs = {m.group(1): m.group(2) for m in MEDIA_DIR.finditer(text)}
        joins = re.compile(r'\b(%s) \.\. "([^"]*)"(\s*\.\.)?' % "|".join(dirs)) if dirs else None
        for i, line in enumerate(text.splitlines(), 1):
            if line.lstrip().startswith("--"):
                continue
            found = [(m.group(1), m.group(2)) for m in MEDIA_PATH.finditer(line)]
            if joins:
                found += [(dirs[m.group(1)] + m.group(2), m.group(3)) for m in joins.finditer(line)]
            for want, joined in found:
                n += 1
                want = want.replace("\\\\", "/")
                if not exists(want, joined):
                    print("FAIL media %s:%d: nothing at %s" % (rel(path), i, want))
                    bad += 1
    print(("ok   " if not bad else "FAIL ") + "media: %d paths named" % n)
    return bad


SECRET_FLAG = re.compile(r'\b(Secret(?!Arguments)\w+)=true')
# predicates the client documents as never secret for the player's own unit
PLAYER_READABLE = {"SecretWhenUnitIdentityRestricted", "SecretWhenUnitNameIdentityRestricted"}
TESTED_BEFORE = {"if", "elseif", "while", "until", "not", "==", "~="}
TESTED_AFTER = {"==", "~=", "and", "or", "then", "do"}
LUA_KEYWORDS = TESTED_BEFORE | TESTED_AFTER | {"return", "else", "in", "local", "end", "repeat", "function"}


@functools.lru_cache(maxsize=None)
def blizzard_check():
    sys.path.insert(0, str(TESTS / "blizzard"))
    import check
    return check


def secret_calls():
    """The functions the pinned client documentation flags as answering secret values, each
    with its flags."""
    flagged, name = {}, None
    for line in (TESTS / "blizzard" / "pinned.txt").read_text(encoding="utf-8").splitlines():
        head = re.match(r"=== (?!event )([\w.]+) ===$", line)
        if head:
            name = head.group(1)
        elif line.startswith("==="):
            name = None
        elif name and line.startswith("{") and line.endswith('Type="Function"}'):
            flags = set(SECRET_FLAG.findall(line))
            if flags:
                flagged[name] = flags
    return flagged


def secret_misuse(name, text, flagged):
    """Lines of one file where a direct call of a flagged function is itself the condition:
    after if, elseif, while, until or not, beside == or ~=, or before and, or, then or do,
    also inside grouping brackets and over a line break. The game raises on such a test of
    a secret, and the stubs cannot. Not covered: a call through a local alias, and a result
    kept in a variable and tested later."""
    code = [t for t in blizzard_check().tokens(text) if t.kind != "comment"]
    lines, bad = text.splitlines(), []

    def is_op(i, *texts):
        return 0 <= i < len(code) and code[i].kind in ("op", "name") and code[i].text in texts

    for i, t in enumerate(code):
        if t.kind != "name" or is_op(i - 1, ".", ":"):
            continue
        fn, j = t.text, i + 1
        while is_op(j, ".") and j + 1 < len(code) and code[j + 1].kind == "name":
            fn, j = fn + "." + code[j + 1].text, j + 2
        if fn not in flagged or not is_op(j, "("):
            continue
        depth, end = 1, j + 1
        while end < len(code) and depth:
            depth += 1 if is_op(end, "(") else -1 if is_op(end, ")") else 0
            end += 1
        if depth:
            continue
        # brackets around the call that only group it: an opening one that follows an
        # operator or a keyword, with its own closing one right after the call
        before = i - 1
        while is_op(before, "(") and is_op(end, ")") and (
                before == 0 or (code[before - 1].kind == "op" and not is_op(before - 1, ")", "]"))
                or (code[before - 1].kind == "name" and code[before - 1].text in LUA_KEYWORDS)):
            before, end = before - 1, end + 1
        own = flagged[fn] <= PLAYER_READABLE and code[j + 1].kind == "string" \
            and code[j + 1].text[1:-1] == "player" and is_op(j + 2, ",", ")")
        if not own and (is_op(before, *TESTED_BEFORE) or is_op(end, *TESTED_AFTER)):
            found = "%s:%d: %s" % (name, t.line, lines[t.line - 1].strip())
            if found not in bad:
                bad.append(found)
    return bad


def secrets():
    flagged = secret_calls()
    cases = {"UnitIsUnit": {"SecretWhenUnitComparisonRestricted"}, "UnitClass": {"SecretWhenUnitIdentityRestricted"}}
    wrong = [src for src, want in (
        ('if UnitIsUnit(u, "player") then', 1), ('if not UnitIsUnit(u, "pet") then', 1),
        ('local same = UnitIsUnit(a, b) == true', 1), ('return x ~= UnitIsUnit(a, b)', 1),
        ('local v = UnitIsUnit(a, f(b)) or false', 1), ('while UnitIsUnit(a, b) do', 1),
        ('if UnitClass(u) then', 1), ('if UnitClass("player") then', 0),
        ('if HB.Call(UnitIsUnit, u, "player") then', 0), ('local same = UnitIsUnit(a, b)', 0),
        ('if secret(UnitIsUnit(a, b)) then', 0), ('bar:SetValue(UnitIsUnit(a, b))', 0),
        ('-- if UnitIsUnit(a, b) then', 0), ('if My.UnitIsUnit(a, b) then', 0),
        ('if (UnitIsUnit(u, "player")) then', 1), ('if UnitIsUnit(\n\tu, "player") then', 1),
        ('local v = "if UnitIsUnit(a, b) then"', 0), ('if (secret(UnitIsUnit(a, b))) then', 0),
        ('if f(UnitIsUnit(a, b)) then', 0), ('local x = (UnitIsUnit(a, b)) and 1', 1),
    ) if len(secret_misuse("case", src, cases)) != want]
    for src in wrong:
        print("FAIL secret scan: wrong answer for: " + src)
    if not flagged:
        print("FAIL secret scan: tests/blizzard/pinned.txt flags no function")
    bad = [b for p in addon_files() for b in secret_misuse(rel(p), p.read_text(encoding="utf-8"), flagged)]
    for b in bad:
        print("FAIL a value the game may hide is tested directly " + b)
    if not (wrong or bad) and flagged:
        print("ok   secret scan: %d flagged functions, none tested directly" % len(flagged))
    return len(wrong) + len(bad) + (0 if flagged else 1)


RAW_PCALL = TESTS / "raw-pcall.json"
LOOK_RULES = TESTS / "look-rules.json"


def off_number(label, counts, allowed, listed_in, unit, hint):
    """How many files have another count than their listed number (a file not listed: 0; a
    listed file with nothing counted: 0), each printed. More fails with the hint. Fewer fails
    too, so the number is lowered in the change that lowered the count and a later one cannot
    climb back to it."""
    bad = 0
    for name in sorted(set(counts) | set(allowed)):
        have, may = counts.get(name, 0), allowed.get(name, 0)
        if have > may:
            print("FAIL %s %s: %d %s, %d allowed; %s" % (label, name, have, unit, may, hint))
        elif have < may:
            print("FAIL %s %s: %d %s, its number is still %d; lower it in tests/%s" % (label, name, have, unit, may, listed_in))
        bad += have != may
    return bad


def raw_pcalls():
    """Each TOC file's count of pcall and xpcall calls against its number in
    tests/raw-pcall.json: a game call goes through HB.Call, HB.Read or HB.PCall."""
    allowed, tokens, counts = json.loads(RAW_PCALL.read_text(encoding="utf-8")), blizzard_check().tokens, {}
    for path in addon_files():
        code = [t for t in tokens(path.read_text(encoding="utf-8")) if t.kind != "comment"]
        counts[rel(path)] = sum(
            1 for i, t in enumerate(code[:-1])
            if t.kind == "name" and t.text in ("pcall", "xpcall") and code[i + 1].text == "(" and code[i + 1].kind == "op"
            and not (i and code[i - 1].kind == "op" and code[i - 1].text in (".", ":")))
    bad = off_number("raw pcall", counts, allowed, RAW_PCALL.name, "calls", "use HB.Call, HB.Read or HB.PCall")
    if not bad:
        print("ok   raw pcall: %d calls in %d files, none off its number" % (sum(counts.values()), sum(1 for n in counts.values() if n)))
    return bad


COLOUR_CODE = re.compile(r"\|c[0-9a-f]{8}", re.I)
CONTROLS = ("Button", "CheckButton", "EditBox", "Slider")


def calls(text, name, counts):
    """How many calls of name in a Lua source have a first argument token that counts(token)
    accepts; comments and strings are no calls."""
    code = [t for t in blizzard_check().tokens(text) if t.kind != "comment"]
    return sum(1 for i, t in enumerate(code[:-2])
               if t.kind == "name" and t.text == name and code[i + 1].kind == "op" and code[i + 1].text == "(" and counts(code[i + 2]))


def typed_colours(text):
    """Colours typed into a Lua source: every colour code in a string (|c and eight hex
    digits, either case; two codes in one string count twice) and every SetTextColor call
    whose first argument is a typed number."""
    strings = [t.text for t in blizzard_check().tokens(text) if t.kind == "string"]
    return sum(len(COLOUR_CODE.findall(s)) for s in strings) + calls(text, "SetTextColor", lambda t: t.kind == "number")


def own_controls(text):
    """Controls a Lua source builds itself: CreateFrame calls whose first argument is the
    string "Button", "CheckButton", "EditBox" or "Slider"."""
    return calls(text, "CreateFrame", lambda t: blizzard_check().string_value(t) in CONTROLS)


LOOK = (
    ("typed colours", "Style.lua", typed_colours, "colours",
     "take the colour from HB.Style (S.COLORS, S.ColorText, S.DimText), or raise the number and give the reason in the change"),
    ("own controls", "Widgets.lua", own_controls, "controls",
     "build it with HB.UI (Widgets.lua), or raise the number and give the reason in the change"),
)


def look_rules():
    """Two look rules, each a count per TOC file against its number in tests/look-rules.json.
    Typed colours (typed_colours; Style.lua is exempt, it holds the colours): a colour comes
    from HB.Style. The listed numbers are the accepted ones: chat and tooltip lines, colours
    that carry a meaning (bag and ammo warnings, quality, class, dispel type), the game's own
    yellow on the map. Own controls (own_controls; Widgets.lua is exempt, it is the kit): a
    control comes from HB.UI. The listed numbers are the accepted ones: list rows, icon and
    item buttons, secure buttons (the trade panel's conjure buttons among them), drag handles,
    multi-line edit boxes. A count cannot tell one use from another: replacing a listed use by
    a new one in the same file passes, so a review still reads the diff."""
    import contextlib
    import io
    wrong = ["%s for: %s" % (count.__name__, src) for count, src, want in (
        (typed_colours, 'fs:SetText("|cff999999?|r")', 1), (typed_colours, 'x = "|cFFff0000a|r |c80ffffffb|r"', 2),
        (typed_colours, "fs:SetTextColor(1, 0.82, 0)", 1), (typed_colours, "fs:SetTextColor(S.Color(token))", 0),
        (typed_colours, "fs:SetTextColor(r, 1, 1)", 0), (typed_colours, "-- fs:SetTextColor(1, 1, 1) |cff999999", 0),
        (typed_colours, 'local s = "fs:SetTextColor(1, 1, 1)"', 0), (typed_colours, 'x = "|cff%02x%02x%02x%s|r"', 0),
        (typed_colours, "x = [[|cff00ff00ok|r]]", 1),
        (own_controls, 'CreateFrame("Button", nil, parent)', 1), (own_controls, "CreateFrame('EditBox', name)", 1),
        (own_controls, 'CreateFrame("Frame", nil, parent)', 0), (own_controls, 'CreateFrame(kind, "Button")', 0),
        (own_controls, '-- CreateFrame("Button")', 0), (own_controls, 'local s = "CreateFrame(\\"Button\\")"', 0),
        (own_controls, 'CreateFrame("CheckButton") CreateFrame("Slider")', 2), (own_controls, 'HB.UI.Button(parent, "x")', 0),
    ) if count(src) != want]
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        differ = off_number("probe", {"more.lua": 2, "new.lua": 1, "same.lua": 3, "less.lua": 1},
                            {"more.lua": 1, "same.lua": 3, "less.lua": 2, "gone.lua": 1}, "x.json", "things", "the hint")
    said = out.getvalue()
    if differ != 4 or said.count("the hint") != 2 or said.count("lower it in tests/x.json") != 2 or "same.lua" in said:
        wrong.append("off_number: %d differ, said:\n%s" % (differ, said))
    for w in wrong:
        print("FAIL look rules: wrong answer, " + w)
    listed, bad = json.loads(LOOK_RULES.read_text(encoding="utf-8")), len(wrong)
    for label, exempt, count, unit, hint in LOOK:
        counts = {rel(p): count(p.read_text(encoding="utf-8")) for p in addon_files() if rel(p) != exempt}
        off = off_number(label, counts, listed.get(label, {}), LOOK_RULES.name, unit, hint)
        if not off:
            print("ok   %s: %d %s in %d files, none off its number" % (label, sum(counts.values()), unit, sum(1 for n in counts.values() if n)))
        bad += off
    return bad


def blizzard():
    check = blizzard_check()
    import test_check
    return test_check.main() + check.main([])


def tools():
    sys.path.insert(0, str(TESTS / "tools"))
    import test_guide_facts
    import test_profession_recipes
    import test_unread
    return test_guide_facts.main() + test_profession_recipes.main() + test_unread.main()


if __name__ == "__main__":
    args = sys.argv[1:]
    gate = "--gate" in args
    names = [a for a in args if a != "--gate"]
    if len(names) > 1 or any(a.startswith("-") for a in names) or (names and gate):
        sys.exit("\n".join(__doc__.splitlines()[2:7]))
    if names:
        print("partial run: only the behaviour tests of files named *%s*" % names[0])
        sys.exit(1 if behaviour(names[0]) else 0)
    bad = lint() + python_lint() + syntax() + media() + secrets() + raw_pcalls() + look_rules() + probes(gate) + blizzard() + wire() + tools()
    if not bad:
        bad = behaviour()
    sys.exit(1 if bad else 0)
