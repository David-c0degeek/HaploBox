"""HaploBox's Blizzard touch points: what our code takes from the game's UI, and what a patch changed.

Usage:
  python tests/blizzard/check.py                       coverage (tests/run.py runs it)
  python tests/blizzard/check.py --ui <ui source>      patch check against a new UI source
  python tests/blizzard/check.py --ui <ui source> --update
                                                       re-pin after the patch check was reviewed

<ui source> is a checkout of the WoW Forever UI source (wow-ui-source, the Forever branch),
the directory holding Interface/ and version.txt. Read docs/code-rules.md, "Blizzard touch
points", for the rules and the patch-day steps.

Two layers:
  contracts  tests/blizzard/contracts.json: one entry per thing our code relies on Blizzard
             doing (a frame we park, hide, move or hook, a method we hook, a frame we look up
             by name). Each lists the Blizzard symbols it depends on ("symbols", checked
             against the UI source) and the ones the UI source cannot show ("unchecked": the
             client's global strings, engine functions without documentation), which the patch
             check lists for a look by hand), and the ones the source must never call
             ("uncalled": a game path that would undo what we do, dormant on Forever; the
             patch check reports a call to one) or must keep calling ("called": what our
             hooks hook; the patch check reports one nothing calls any more); the lines of ours that depend on it carry a
             "blizzard: <id>" tag in a comment.
  usage      found by reading our code: every Blizzard frame, template, font, mixin, API
             function, Enum table, event and .luacheckrc read_global our code names. No tags
             needed.
pins.json holds the hash of each contract symbol and each used name at the pinned build;
pinned.txt holds their text, so a change can be shown as a diff.
"""
import argparse
import difflib
import hashlib
import json
import pathlib
import re
import sys
import xml.etree.ElementTree as ET
import xml.parsers.expat

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
CONTRACTS = HERE / "contracts.json"
PINS = HERE / "pins.json"
PINNED = HERE / "pinned.txt"
NAMES = HERE / "names.txt"

# WoW Forever is the game type camelot of the mainline family ([Game] and [Family] in a TOC)
GAME = {"camelot", "mainline"}
# frames whose public use is the documented API (a parent, the tooltip); naming them is no touch point
EXEMPT = {"UIParent", "GameTooltip"}
# other addons' globals, read through _G
OTHER_ADDONS = {"LibQuestieDB", "LibStub", "HaploLeveling"}
# shared helpers that act on a game frame they are given: every call names its contract
HELPERS = {("Kit", "ParkBlizzard"), ("Kit", "HideBlizzard")}
# what changes a frame (a read such as GetPoint or IsShown is no touch point)
CHANGES = {"SetParent", "SetPoint", "ClearAllPoints", "SetAllPoints", "SetScript", "HookScript", "Hide",
           "Show", "SetShown", "UnregisterAllEvents", "UnregisterEvent", "RegisterEvent", "SetScale",
           "SetSize", "SetAlpha", "EnableMouse", "SetFrameStrata", "SetFrameLevel", "SetWidth",
           "SetHeight", "SetMovable", "SetUserPlaced", "SetAttribute", "SetClampedToScreen",
           "SetIgnoreParentScale", "SetIgnoreParentAlpha", "AddDataProvider", "RemoveDataProvider"}
# a string given as one of these fields is text for the player, not a frame's name
UI_TEXT = {"title", "text", "label", "tooltip"}
TAG = re.compile(r"blizzard:\s*([a-z0-9-]+(?:\s*,\s*[a-z0-9-]+)*)")


# ---------------------------------------------------------------- Lua tokens

LUA_TOKEN = re.compile(r"""(?P<long>--\[=*\[|\[=*\[)|(?P<comment>--[^\n]*)"""
                       r"""|(?P<string>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|(?P<name>[A-Za-z_]\w*)"""
                       r"""|(?P<number>0[xX][0-9a-fA-F]+|(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?)"""
                       r"""|(?P<space>\s+)|(?P<op>\.\.\.|\.\.|==|~=|<=|>=|::|.)""", re.S)
OPENERS = {"function", "do", "if", "repeat", "{", "(", "["}
CLOSERS = {"end", "until", "}", ")", "]"}


class Tok:
    __slots__ = ("kind", "text", "line", "start", "end")

    def __init__(self, kind, text, line, start, end):
        self.kind, self.text, self.line, self.start, self.end = kind, text, line, start, end


def tokens(src):
    """Every token of a Lua source but white space; comments are kept (kind "comment")."""
    out, pos, line = [], 0, 1
    while pos < len(src):
        m = LUA_TOKEN.match(src, pos)
        kind, end = m.lastgroup, m.end()
        if kind == "long":
            eq = m.group().count("=")
            close = src.find("]" + "=" * eq + "]", end)
            end = len(src) if close < 0 else close + eq + 2
            kind = "comment" if m.group().startswith("--") else "string"
        text = src[pos:end]
        if kind != "space":
            out.append(Tok(kind, text, line, pos, end))
        line += text.count("\n")
        pos = end
    return out


def opens(t):
    return t.text in OPENERS and t.kind in ("name", "op")


def closes(t):
    return t.text in CLOSERS and t.kind in ("name", "op")


def pairs(code):
    """Index of each opener (function, do, if, repeat, brackets) to its closer."""
    match, stack = {}, []
    for i, t in enumerate(code):
        if opens(t):
            stack.append(i)
        elif closes(t) and stack:
            match[stack.pop()] = i
    return match


def string_value(t):
    if t.kind != "string":
        return None
    if t.text[0] in "\"'":
        return t.text[1:-1]
    return re.sub(r"^\[=*\[\n?|\]=*\]$", "", t.text)


def lua_defs(src):
    """The globals a Blizzard Lua file defines: name -> (start, end) of the definition.
    Functions (function A.B:C(), A.B = function), tables (A = {...}) and other top-level
    assignments (to the end of the line). A method's name is kept with "." for ":"."""
    code = [t for t in tokens(src) if t.kind != "comment"]
    match, defs, depth, n = pairs(code), {}, 0, len(code)

    def chain(j):
        parts = [code[j].text]
        while j + 2 < n and code[j + 1].text in (".", ":") and code[j + 2].kind == "name":
            parts.append(code[j + 2].text)
            j += 2
        return ".".join(parts), j

    for i, t in enumerate(code):
        prev = code[i - 1].text if i else ""
        if t.kind == "name" and t.text == "function" and i + 1 < n and code[i + 1].kind == "name" and prev != "local":
            name, _ = chain(i + 1)
            if i in match:
                defs.setdefault(name, []).append((t.start, code[match[i]].end))
        elif t.kind == "name" and depth == 0 and prev not in (".", ":", "local", ",") and t.text not in OPENERS:
            name, j = chain(i)
            if j + 2 < n and code[j + 1].text == "=":
                v = j + 2
                if v in match and code[v].text in ("function", "{"):
                    end = code[match[v]].end
                else:
                    last = v
                    while last + 1 < n and code[last + 1].line == code[v].line:
                        last += 1
                    end = code[last].end
                defs.setdefault(name, []).append((t.start, end))
        if opens(t):
            depth += 1
        elif closes(t):
            depth = max(0, depth - 1)
    return defs


def normalise_lua(text):
    return " ".join(t.text for t in tokens(text) if t.kind != "comment")


def digest(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:12]


# ---------------------------------------------------------------- the UI source

def game_types(text):
    """The game types a TOC directive lists: commas or spaces between them ("wrath, cata" or "vanilla tbc mainline")."""
    return {t for t in re.split(r"[,\s]+", text) if t}


def toc_files(toc):
    """The files a Blizzard TOC loads on WoW Forever (its game type and family)."""
    out, text = [], toc.read_text(encoding="utf-8", errors="replace")
    head = dict(re.findall(r"^##\s*([\w-]+):\s*(.*?)\s*$", text, re.M))
    if head.get("AllowLoad", "").lower() == "glue":
        return out
    allow = head.get("AllowLoadGameType")
    if allow and not GAME & game_types(allow):
        return out
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        allow = re.findall(r"\[AllowLoadGameType ([^\]]*)\]", line)
        exclude = re.findall(r"\[ExcludeLoadGameType ([^\]]*)\]", line)
        if allow and not GAME & {t for a in allow for t in game_types(a)}:
            continue
        if exclude and "camelot" in {t for a in exclude for t in game_types(a)}:
            continue
        path = line.split()[0]
        if path.startswith("[") and not path.startswith(("[Family]", "[Game]")):
            continue
        path = path.replace("[Family]", "Mainline").replace("[Game]", "Camelot").replace("\\", "/")
        out.append(toc.parent / path)
    return out


def loaded_files(ui):
    """Every Lua and XML file of the UI source WoW Forever loads: the TOCs' files and what
    their XML files include, in load order, each once."""
    seen, order = set(), []

    def add(p):
        p = p.resolve()
        if p in seen or not p.exists():
            return
        seen.add(p)
        order.append(p)
        if p.suffix.lower() == ".xml":
            text = p.read_text(encoding="utf-8", errors="replace")
            for f in re.findall(r"<(?:Include|Script)\s[^>]*file=\"([^\"]+)\"", text):
                add(p.parent / f.replace("\\", "/"))

    for toc in sorted((ui / "Interface" / "AddOns").rglob("*.toc")):
        for f in toc_files(toc):
            add(f)
    return order


def xml_elements(path):
    """(element, global name) of each named element; "$parent" in a name is its named
    ancestor's name, as the game builds it."""
    try:
        root = ET.parse(path).getroot()
    except ET.ParseError as e:
        sys.exit("%s does not parse, so its names cannot be read: %s" % (path, e))

    def walk(el, parent):
        name = el.get("name")
        if name and parent:
            name = name.replace("$parent", parent)
        if name and re.match(r"[A-Z]\w*$", name) and el.get("intrinsic") != "true":
            yield el, name
        for child in el:
            yield from walk(child, name if name and "$" not in name else parent)

    yield from walk(root, None)


def xml_scripts(path):
    """The script handlers of a UI XML file (the elements under <Scripts>): [(line, inline Lua)]
    and [(line, "function" | "method", name)] of the handlers that name what they run."""
    bodies, named, stack = [], [], []
    p = xml.parsers.expat.ParserCreate()

    def start(tag, attrs):
        if stack and stack[-1][0] == "Scripts":
            for kind in ("function", "method"):
                if attrs.get(kind):
                    named.append((p.CurrentLineNumber, kind, attrs[kind]))
        stack.append([tag, None, []])

    def text(data):
        el = stack[-1]
        if len(stack) > 1 and stack[-2][0] == "Scripts":
            if el[1] is None:
                el[1] = p.CurrentLineNumber
            el[2].append(data)

    def end(tag):
        _, line, parts = stack.pop()
        if line is not None and "".join(parts).strip():
            bodies.append((line, "".join(parts)))

    p.StartElementHandler, p.CharacterDataHandler, p.EndElementHandler = start, text, end
    p.Parse(path.read_bytes(), True)
    return bodies, named


def xml_text(el, whole):
    tag = el.tag.split("}")[-1]
    if not whole:
        return "<%s %s>" % (tag, " ".join('%s="%s"' % kv for kv in sorted(el.attrib.items())))
    return ET.tostring(el, encoding="unicode")


class Source:
    """What a UI source defines: names (frames, templates, fonts, mixins), Lua globals and the
    API documentation, read once."""

    def __init__(self, ui):
        self.ui = ui
        version = ui / "version.txt"
        self.build = version.read_text(encoding="utf-8").strip() if version.exists() else "unknown"
        self.files = loaded_files(ui)
        if not self.files:
            sys.exit("no file loads on WoW Forever under %s: is it the UI source?" % (ui / "Interface" / "AddOns"))
        self.kinds = {}     # name -> frame | template | font | mixin
        self.xml = {}       # name -> [(file, element)]
        self.lua_text = {}  # file -> source
        for f in self.files:
            if f.suffix.lower() == ".xml":
                for el, name in xml_elements(f):
                    tag = el.tag.split("}")[-1]
                    kind = "font" if tag in ("Font", "FontFamily") else ("template" if el.get("virtual") == "true" else "frame")
                    self.kinds.setdefault(name, kind)
                    self.xml.setdefault(name, []).append((f, el))
            elif f.suffix.lower() == ".lua":
                src = f.read_text(encoding="utf-8", errors="replace")
                self.lua_text[f] = src
                for name in re.findall(r"CreateFrame\(\s*\"\w+\"\s*,\s*\"([A-Z]\w*)\"", src):
                    self.kinds.setdefault(name, "frame")
                for name in re.findall(r"^(\w+Mixin)\s*=", src, re.M):
                    self.kinds[name] = "mixin"
        self._defs = {}
        self.api = self._api()

    def _api(self):
        """API documentation entries: "C_Map.GetAreaInfo", "GetQuestID", "event MODIFIER_STATE_CHANGED",
        "Enum.TooltipDataType", "method GetScale" (a widget method: every class that documents it,
        one line each, sorted by class) -> their table as text."""
        from lupa import lua51
        lua = lua51.LuaRuntime(unpack_returned_tuples=True)
        lua.execute("""
            local docs, paths = {}, {}
            -- a documentation value naming a game table (Enum.X.Y, Constants.X) is kept as its path
            local proxy
            local function arith(op)
                return function(a, b) return proxy((paths[a] or tostring(a)) .. op .. (paths[b] or tostring(b))) end
            end
            local meta = { __add = arith("+"), __sub = arith("-"), __mul = arith("*"), __div = arith("/"),
                __concat = arith(".."), __unm = function(a) return proxy("-" .. paths[a]) end }
            meta.__index = function(t, k)
                local child = proxy(paths[t] .. "." .. tostring(k))
                rawset(t, k, child)
                return child
            end
            function proxy(path)
                local p = setmetatable({}, meta)
                paths[p] = path
                return p
            end
            setmetatable(_G, { __index = function(_, k) return proxy(k) end })
            APIDocumentation = { AddDocumentationTable = function(_, t) docs[#docs + 1] = t end }
            local function dump(v)
                if paths[v] then return paths[v] end
                if type(v) ~= "table" then return type(v) == "string" and string.format("%q", v) or tostring(v) end
                local keys, out = {}, {}
                for k in pairs(v) do keys[#keys + 1] = k end
                table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
                for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
                return "{" .. table.concat(out, ",") .. "}"
            end
            function API_ENTRIES()
                local out, methods = {}, {}
                for _, t in ipairs(docs) do
                    local ns = t.Namespace and (t.Namespace .. ".") or ""
                    for _, f in ipairs(t.Functions or {}) do
                        if t.Type == "ScriptObject" then
                            methods[f.Name] = methods[f.Name] or {}
                            methods[f.Name][#methods[f.Name] + 1] = tostring(t.Name) .. ": " .. dump(f)
                        else
                            out[ns .. f.Name] = dump(f)
                        end
                    end
                    for _, e in ipairs(t.Events or {}) do out["event " .. e.LiteralName] = dump(e) end
                    for _, e in ipairs(t.Tables or {}) do
                        if e.Type == "Enumeration" then out["Enum." .. e.Name] = dump(e) end
                    end
                end
                for name, lines in pairs(methods) do
                    table.sort(lines)
                    out["method " .. name] = table.concat(lines, "\\n")
                end
                return out
            end""")
        docs = self.ui / "Interface" / "AddOns" / "Blizzard_APIDocumentationGenerated"
        for f in sorted(docs.glob("*.lua")):
            try:
                lua.execute(f.read_text(encoding="utf-8", errors="replace"))
            except Exception as e:  # a file the stub cannot run is reported, not skipped silently
                print("WARN api documentation %s: %s" % (f.name, e))
        return dict(lua.globals().API_ENTRIES().items())

    def lua_defs(self, f):
        if f not in self._defs:
            self._defs[f] = lua_defs(self.lua_text[f])
        return self._defs[f]

    def symbol(self, name, whole=True):
        """[(file, original text, normalised text)] of a Blizzard symbol, in load order; [] when
        the source no longer defines it."""
        key = name.replace(":", ".")
        last = key.split(".")[-1]
        out = []
        for f in self.files:
            if f.suffix.lower() == ".lua":
                if last not in self.lua_text[f]:
                    continue
                for s, e in self.lua_defs(f).get(key, []):
                    text = self.lua_text[f][s:e]
                    out.append((self.rel(f), text, normalise_lua(text)))
        for f, el in self.xml.get(key, []):
            text = xml_text(el, whole)
            out.append((self.rel(f), text, re.sub(r"\s+", " ", text)))
        if not out and name in self.api:
            out.append(("API documentation", self.api[name], self.api[name]))
        return out

    def calls(self, name):
        """["file:line", ...] where the source calls a function ("F") or any method of that name
        ("A:B", "A.B": x:B( or x.B(, whatever x is), in Lua files and in the XML's script
        handlers (inline Lua, function="F", method="B"); a definition is not a call."""
        last = name.replace(":", ".").split(".")[-1]
        method = last != name
        out = []

        def in_lua(text, first_line):
            code = [t for t in tokens(text) if t.kind != "comment"]
            for i, t in enumerate(code[:-1]):
                if t.kind != "name" or t.text != last or code[i + 1].text != "(":
                    continue
                if ((code[i - 1].text if i else "") in (".", ":")) != method:
                    continue
                j = i
                while j >= 2 and code[j - 1].text in (".", ":") and code[j - 2].kind == "name":
                    j -= 2
                if not (j and code[j - 1].text == "function"):
                    yield first_line + t.line - 1

        for f in self.files:
            if f.suffix.lower() == ".lua" and last in self.lua_text[f]:
                out += ["%s:%d" % (self.rel(f), ln) for ln in in_lua(self.lua_text[f], 1)]
            elif f.suffix.lower() == ".xml":
                bodies, named = xml_scripts(f)
                for first, text in bodies:
                    if last in text:
                        out += ["%s:%d" % (self.rel(f), ln) for ln in in_lua(text, first)]
                out += ["%s:%d" % (self.rel(f), ln) for ln, kind, n in named
                        if n == last and (kind == "method") == method]
        return out

    def defined(self, name):
        head = name.split(".")[0]
        if head in self.kinds or name in self.api:
            return True
        return any(re.search(r"(?m)^(?:function\s+)?" + re.escape(head) + r"\b", s) for s in self.lua_text.values())

    def rel(self, f):
        return f.relative_to(self.ui.resolve()).as_posix()


# ---------------------------------------------------------------- our code

def addon_files():
    lines = (ROOT / "HaploBox.toc").read_text(encoding="utf-8").splitlines()
    return [ROOT / ln.strip() for ln in lines if ln.strip() and not ln.startswith("#")]


def read_names():
    names = {}
    if NAMES.exists():
        for line in NAMES.read_text(encoding="utf-8").splitlines():
            kind, _, name = line.partition(" ")
            if name:
                names[name] = kind
    return names


def tag_spans(code, comments, match):
    """line -> set of contract ids: a tag covers its own line or, alone on its line, the next
    line with code; and every line up to the close of a block that line opens."""
    code_lines = sorted({t.line for t in code})
    first_on = {}
    for i, t in enumerate(code):
        first_on.setdefault(t.line, i)
    covered = {}
    for c in comments:
        m = TAG.search(c.text)
        if not m:
            continue
        ids = {x.strip() for x in m.group(1).split(",")}
        line = c.line
        if line not in first_on:
            later = [ln for ln in code_lines if ln > line]
            if not later:
                continue
            line = later[0]
        last = line
        i = first_on[line]
        while i < len(code) and code[i].line <= last:
            if i in match:
                last = max(last, code[match[i]].line)
            i += 1
        for ln in range(line, last + 1):
            covered.setdefault(ln, set()).update(ids)
    return covered


def lua_touches(code, match, names):
    """(line, why) of each place that must carry a tag."""
    frames = {n for n, k in names.items() if k in ("frame", "mixin")} - EXEMPT
    out, n = [], len(code)

    def at(i):
        return code[i] if 0 <= i < n else Tok("", "", 0, 0, 0)

    for i, t in enumerate(code):
        prev, nxt = at(i - 1), at(i + 1)
        if t.kind == "name" and prev.text in (".", ":"):
            if (prev.text == "." and at(i - 2).text, t.text) in HELPERS and nxt.text == "(" and at(i - 3).text != "function":
                out.append((t.line, "a call of " + at(i - 2).text + "." + t.text))
            continue
        if t.kind == "name" and t.text == "hooksecurefunc" and nxt.text == "(" and at(i + 2).text != "HB":
            out.append((t.line, "hooksecurefunc"))
        elif t.kind == "name" and t.text == "_G" and nxt.text in (".", "["):
            key = at(i + 2)
            literal = key.text if nxt.text == "." else (string_value(key) if at(i + 3).text == "]" else None)
            write = nxt.text == "[" and i + 1 in match and at(match[i + 1] + 1).text == "="
            if not write and not (literal and (literal.startswith("HaploBox") or literal in OTHER_ADDONS)):
                out.append((t.line, "_G lookup"))
        elif t.kind == "name" and t.text == "rawget" and nxt.text == "(" and at(i + 2).text == "_G":
            literal = string_value(at(i + 4))
            if not (literal and (literal.startswith("HaploBox") or literal in OTHER_ADDONS)):
                out.append((t.line, "_G lookup"))
        elif t.kind == "name" and names.get(t.text) == "mixin":
            out.append((t.line, "game mixin " + t.text))
        elif t.kind == "name" and t.text in frames:
            changed = nxt.text == ":" and at(i + 2).text in CHANGES
            taken = nxt.text == "." or (prev.text in ("=", "return") and nxt.text != "=")
            if changed or taken:
                out.append((t.line, "game frame " + t.text))
        elif t.kind == "string" and any(names.get(p) == "template" for p in template_list(string_value(t))):
            out.append((t.line, "game template " + string_value(t)))
        elif t.kind == "string" and names.get(string_value(t)) in ("frame", "mixin") and string_value(t) not in EXEMPT:
            if not (prev.text == "=" and at(i - 2).text in UI_TEXT):
                out.append((t.line, "game frame name " + string_value(t)))
    return out


def lua_hooks(code):
    """(line, hooked) of each hooksecurefunc whose target is written out: "Name" for a global
    function, "C_X.Name" for a namespace function, ":Name" for a method of a frame or mixin."""
    out = []
    for i, t in enumerate(code):
        if not (t.kind == "name" and t.text == "hooksecurefunc" and i + 2 < len(code) and code[i + 1].text == "("):
            continue
        first, second = code[i + 2], code[i + 3] if i + 3 < len(code) else None
        if first.kind == "string":
            out.append((t.line, string_value(first)))
        elif first.kind == "name" and first.text != "HB" and second is not None and second.text == "," \
                and code[i + 4].kind == "string":
            method = string_value(code[i + 4])
            out.append((t.line, first.text + "." + method if first.text.startswith("C_") else ":" + method))
    return out


def unlisted_hooks(path, covered, contracts, widget_methods):
    """Hooks of a game function the contracts tagging the line do not list under "called"."""
    code = [t for t in tokens(path.read_text(encoding="utf-8")) if t.kind != "comment"]
    out = []
    for line, hooked in lua_hooks(code):
        called = [s for cid in covered.get(line, ()) for s in contracts.get(cid, {}).get("called", [])]
        if hooked.startswith(":"):
            ok = hooked[1:] in widget_methods or any(s.endswith(hooked) for s in called)
        else:
            ok = hooked in called
        if not ok:
            out.append("%s:%d: hook of %s is not listed under called" % (path.name, line, hooked.lstrip(":")))
    return out


def scan_lua(path, names):
    src = path.read_text(encoding="utf-8")
    toks = tokens(src)
    code = [t for t in toks if t.kind != "comment"]
    match = pairs(code)
    return lua_touches(code, match, names), tag_spans(code, [t for t in toks if t.kind == "comment"], match)


def template_list(value):
    """The names in a template or mixin list ("A, B")."""
    return [x.strip() for x in value.split(",") if x.strip()] if value else []


def read_xml(path):
    """Our XML as the game parses it: [(line, element, attributes)] of each start tag and
    [(line, text)] of each comment."""
    starts, comments = [], []
    p = xml.parsers.expat.ParserCreate()
    p.StartElementHandler = lambda name, attrs: starts.append((p.CurrentLineNumber, name, attrs))
    p.CommentHandler = lambda text: comments.append((p.CurrentLineNumber, text))
    p.Parse(path.read_bytes(), True)
    return starts, comments


def xml_refs(path):
    """(line, "mixin" | "template", name) of each mixin and inherited template our XML names."""
    starts, _ = read_xml(path)
    return [(line, "mixin" if attr == "mixin" else "template", name)
            for line, _, attrs in starts for attr in ("mixin", "inherits") for name in template_list(attrs.get(attr))]


def scan_xml(path, names):
    """Like scan_lua: a tag comment covers the next start tag (or one on its own line)."""
    starts, comments = read_xml(path)
    touches = [(line, "game %s %s" % (kind, name)) for line, kind, name in xml_refs(path) if names.get(name) == kind]
    covered = {}
    for line, text in comments:
        m = TAG.search(text)
        if not m:
            continue
        later = [ln for ln, _, _ in starts if ln >= line]
        if later:
            covered.setdefault(later[0], set()).update(x.strip() for x in m.group(1).split(","))
    return touches, covered


def coverage(names=None, contracts=None, files=None):
    """Problems: untagged touch points, tags naming no contract, contracts no line names."""
    names = read_names() if names is None else names
    contracts = json.loads(CONTRACTS.read_text(encoding="utf-8"))["contracts"] if contracts is None else contracts
    problems, used = [], set()
    widget_methods = {k[len("method "):] for k in json.loads(PINS.read_text(encoding="utf-8"))["symbols"]
                      if k.startswith("method ")}
    if not names:
        problems.append("tests/blizzard/names.txt is missing: run the patch check with --update")
    files = addon_files() if files is None else files
    if not files:
        problems.append("HaploBox.toc lists no file: nothing was checked")
    for path in files:
        scan = scan_xml if path.suffix.lower() == ".xml" else scan_lua
        touches, covered = scan(path, names)
        for ids in covered.values():
            used |= ids
            for bad in sorted(ids - contracts.keys()):
                problems.append("%s: tag names no contract: %s" % (path.name, bad))
        for line, why in touches:
            if not covered.get(line):
                problems.append("%s:%d: untagged Blizzard touch point (%s)" % (path.name, line, why))
        if scan is scan_lua:
            problems += unlisted_hooks(path, covered, contracts, widget_methods)
    for cid in sorted(contracts.keys() - used):
        problems.append("contract %s: no line of ours carries its tag" % cid)
    for cid, c in sorted(contracts.items()):
        if not any(c.get(k) for k in ("symbols", "unchecked", "uncalled", "called")) or not c.get("why"):
            problems.append("contract %s: needs why and at least one symbol" % cid)
    return problems


def our_usage(known):
    """Blizzard names our code uses -> ["file:line", ...]: frames, templates, fonts, mixins
    (as a name or a string), API functions, Enum tables, events (as strings) and widget methods
    ("method Name": a name after "." or ":" on any receiver, or a string of that name). known: the
    names to look for, those of the new source and every one pinned before, so a name the
    new source dropped is still found where our code uses it."""
    used = {}

    def note(name, where):
        used.setdefault(name, [])
        if where not in used[name]:
            used[name].append(where)

    for path in addon_files():
        if path.suffix.lower() == ".xml":
            for line, _, name in xml_refs(path):
                if name in known:
                    note(name, "%s:%d" % (path.name, line))
            continue
        code = [t for t in tokens(path.read_text(encoding="utf-8")) if t.kind != "comment"]
        for i, t in enumerate(code):
            where = "%s:%d" % (path.name, t.line)
            if t.kind == "string":
                v = string_value(t)
                if "event " + v in known:
                    note("event " + v, where)
                if "method " + v in known:
                    note("method " + v, where)
                for part in template_list(v) if "," in v else [v]:
                    if part in known:
                        note(part, where)
                continue
            if t.kind != "name":
                continue
            if i and code[i - 1].text in (".", ":"):
                if "method " + t.text in known:
                    note("method " + t.text, where)
                continue
            if i + 2 < len(code) and code[i + 1].text == "." and code[i + 2].kind == "name":
                dotted = t.text + "." + code[i + 2].text
                if dotted in known:
                    note(dotted, where)
                    continue
            if t.text in known:
                note(t.text, where)
    return used


def read_globals():
    rc = (ROOT / ".luacheckrc").read_text(encoding="utf-8")
    block = rc[rc.index("read_globals = {"):]
    return sorted(set(re.findall(r'"([A-Za-z_]\w*)"', block[:block.index("\n}")])))


# ---------------------------------------------------------------- pins

def pin_all(src, contracts, used):
    pins, texts, missing = {}, {}, []
    wanted = {s: True for c in contracts.values() for s in c.get("symbols", []) + c.get("uncalled", [])}
    for name in used:
        if name in src.api:
            continue
        wanted.setdefault(name, False)
    for name, whole in sorted(wanted.items()):
        found = src.symbol(name, whole)
        if not found:
            if whole:
                missing.append(name)
            continue
        pins[name] = {"hash": digest("\n".join(n for _, _, n in found)), "files": [f for f, _, _ in found]}
        texts[name] = "\n".join("-- %s\n%s" % (f, t) for f, t, _ in found)
    for name in sorted(used):
        if name in src.api:
            pins[name] = {"hash": digest(src.api[name]), "files": ["API documentation"]}
            texts[name] = src.api[name]
    return pins, texts, missing


def read_pinned():
    out, name, buf = {}, None, []
    if PINNED.exists():
        for line in PINNED.read_text(encoding="utf-8").splitlines():
            m = re.match(r"^=== (.+) ===$", line)
            if m:
                if name is not None:
                    out[name] = "\n".join(buf)
                name, buf = m.group(1), []
            else:
                buf.append(line)
        if name is not None:
            out[name] = "\n".join(buf)
    return out


def write_pinned(texts):
    # Keep upstream indentation on content lines without committing trailing spaces.
    sections = []
    for key in sorted(texts):
        body = "\n".join(line.rstrip() for line in texts[key].rstrip("\n").split("\n"))
        sections.append("=== %s ===\n%s\n" % (key, body))
    PINNED.write_text("".join(sections), encoding="utf-8")


def patch_check(ui, update):
    src = Source(ui)
    contracts = json.loads(CONTRACTS.read_text(encoding="utf-8"))["contracts"]
    names = dict(src.kinds)
    old = json.loads(PINS.read_text(encoding="utf-8")) if PINS.exists() else {"build": None, "symbols": {}, "globals": []}
    used = our_usage(set(names) | set(src.api) | set(old["symbols"]) | set(read_globals()))
    old_text = read_pinned()
    pins, texts, missing = pin_all(src, contracts, used)
    owners = {}
    for cid, c in contracts.items():
        for s in c.get("symbols", []) + c.get("uncalled", []) + c.get("called", []):
            if cid not in owners.get(s, []):
                owners.setdefault(s, []).append(cid)
    tags = contract_lines()
    report = []

    def ours(name):
        lines = [where for cid in owners.get(name, []) for where in tags.get(cid, [])] + used.get(name, [])
        return ", ".join(dict.fromkeys(lines)) or "-"

    gone = sorted(n for n in used if n in old["symbols"] and n not in pins and n not in missing)
    for name in missing:
        report.append("MISSING %s (contract %s): not defined by the new source\n  ours: %s"
                      % (name, ", ".join(owners.get(name, [])), ours(name)))
    for name in gone:
        report.append("MISSING %s: not defined by the new source\n  ours: %s" % (name, ours(name)))
    called, dropped = {}, []
    for cid, c in sorted(contracts.items()):
        for name in c.get("uncalled", []):
            where = src.calls(name)
            if where:
                called[name] = where
                report.append("CALLED %s (contract %s): the source now calls it, a path that undoes ours\n  at: %s\n  ours: %s"
                              % (name, cid, ", ".join(where), ours(name)))
        for name in c.get("called", []):
            if not src.calls(name):
                dropped.append(name)
                report.append("NOT CALLED %s (contract %s): nothing in the source calls it, so our hook on it never runs\n  ours: %s"
                              % (name, cid, ours(name)))
    for name, was in sorted(old["symbols"].items()):
        now = pins.get(name)
        if now and now["hash"] != was["hash"]:
            diff = difflib.unified_diff(old_text.get(name, "").splitlines(), texts[name].splitlines(),
                                        "pinned " + str(old["build"]), "new " + src.build, lineterm="", n=2)
            report.append("CHANGED %s%s\n  ours: %s\n%s" % (
                name, " (contract %s)" % ", ".join(owners[name]) if name in owners else "", ours(name),
                "\n".join("  " + d for d in diff)))
        elif now and now["files"] != was["files"]:
            report.append("MOVED %s: %s -> %s\n  ours: %s" % (name, was["files"], now["files"], ours(name)))
    for name in sorted(pins.keys() - old["symbols"].keys()):
        report.append("NEW %s: used or listed since the last pin, nothing to compare\n  ours: %s" % (name, ours(name)))
    globals_now = [g for g in read_globals() if src.defined(g)]
    for g in sorted(set(old.get("globals", [])) - set(globals_now)):
        report.append("GONE global %s (.luacheckrc read_globals): the new source no longer defines it" % g)
    print("pinned build %s, UI source %s (%d files loaded on Forever)" % (old["build"], src.build, len(src.files)))
    print("\n".join(report) if report else "no Blizzard touch point changed")
    hand = ["  %s: %s\n    ours: %s" % (cid, ", ".join(c["unchecked"]), ", ".join(tags.get(cid, [])) or "-")
            for cid, c in sorted(contracts.items()) if c.get("unchecked")]
    if hand:
        print("check by hand in the game (the UI source does not show them):\n" + "\n".join(hand))
    documented = {k.split(".")[0] for k in src.api}   # a namespace is checked through its members
    blind = [g for g in read_globals() if not src.defined(g) and g not in documented]
    if blind:
        print("not checkable from the UI source (.luacheckrc read_globals it neither defines nor documents; "
              "a patch that drops one is not reported): " + ", ".join(blind))
    if update:
        if missing or gone:
            print("FAIL --update: names our code relies on that the source does not define: " + ", ".join(missing + gone))
            return 1
        if called:
            print("FAIL --update: the source calls what a contract lists as uncalled: " + ", ".join(sorted(called)))
            return 1
        if dropped:
            print("FAIL --update: nothing in the source calls what a contract lists as called: " + ", ".join(sorted(set(dropped))))
            return 1
        PINS.write_text(json.dumps({"build": src.build, "symbols": pins, "globals": globals_now}, indent=1, sort_keys=True) + "\n",
                        encoding="utf-8")
        write_pinned(texts)
        NAMES.write_text("".join("%s %s\n" % (k, n) for n, k in sorted(names.items()) if k in ("frame", "mixin", "template")),
                         encoding="utf-8")
        print("pinned at " + src.build)
        return 0
    return 1 if report else 0


def contract_lines():
    """contract id -> ["file:line", ...] of the lines its tag covers that are touch points or tags."""
    names, out = read_names(), {}
    for path in addon_files():
        scan = scan_xml if path.suffix.lower() == ".xml" else scan_lua
        touches, covered = scan(path, names)
        lines = {ln for ln, _ in touches}
        # Engine calls can have a contract without a frame or hook touch point.
        first, matched = {}, set()
        for ln, ids in covered.items():
            for cid in ids:
                first.setdefault(cid, ln)
                if not lines or ln in lines:
                    out.setdefault(cid, []).append("%s:%d" % (path.name, ln))
                    matched.add(cid)
        for cid, ln in first.items():
            if cid not in matched:
                out.setdefault(cid, []).append("%s:%d" % (path.name, ln))
    return out


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--ui", type=pathlib.Path, help="the WoW Forever UI source (holds Interface/ and version.txt)")
    ap.add_argument("--update", action="store_true", help="re-pin every contract symbol and used name at this source")
    args = ap.parse_args(argv)
    if args.update and not args.ui:
        ap.error("--update needs --ui")
    if args.ui:
        return patch_check(args.ui, args.update)
    problems = coverage()
    for p in problems:
        print("FAIL blizzard " + p)
    if not problems:
        print("ok   blizzard touch points: every one tagged, every tag a contract")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
