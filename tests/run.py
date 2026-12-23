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
  1b. Media and probes: every path into the addon's own folder that a Lua file names exists;
     the temporary probes still in the code are listed (--gate fails on them).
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


def blizzard():
    sys.path.insert(0, str(TESTS / "blizzard"))
    import check
    import test_check
    return test_check.main() + check.main([])


def tools():
    sys.path.insert(0, str(TESTS / "tools"))
    import test_guide_facts
    import test_profession_recipes
    return test_guide_facts.main() + test_profession_recipes.main()


if __name__ == "__main__":
    args = sys.argv[1:]
    gate = "--gate" in args
    names = [a for a in args if a != "--gate"]
    if len(names) > 1 or any(a.startswith("-") for a in names) or (names and gate):
        sys.exit("\n".join(__doc__.splitlines()[2:7]))
    if names:
        print("partial run: only the behaviour tests of files named *%s*" % names[0])
        sys.exit(1 if behaviour(names[0]) else 0)
    bad = lint() + python_lint() + syntax() + media() + probes(gate) + blizzard() + wire() + tools()
    if not bad:
        bad = behaviour()
    sys.exit(1 if bad else 0)
