"""List names the shipped Lua declares and nothing reads, for a cleanup audit.

Usage: python tools/unread.py

Four kinds of declaration are looked at: a function put in a table field (function A.b(),
A.b = function, an entry "b = function" of a table), a field that hands out a named value
in a table assigned to a field of the addon table (HB.X = { Go = go }: most often a
function, so it is listed as "field"), a key of a defaults table, and the key of a settings
row that stores a value ({ "key", "toggle", ... }). Left out: saved data (a table assigned
under HB.db, and entries whose value is not a function or a name), the test hooks (anything
under .Test), which only tests read by design, and names in capitals, which are event
handlers found by name. A name is read when it appears anywhere else in the shipped files
as a name or as a whole string; every declaration of the name, of any kind, is left out, so
a key that only its default and its settings row name is still listed. A name that only
the tests read is listed as "tests only".

The list holds candidates, not findings: a key built at run time (db[prefix .. id]) and a
field another addon or the game reads look unread here. Reading is by name alone, so a name
that is also used for something else is never listed.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent / "tests" / "blizzard"))
import check  # noqa: E402

ADDON = {"HB", "HaploBox"}
DEFAULTS = {"defaults", "DEFAULTS"}
STORED = {"toggle", "cycle", "scale", "slider", "text"}
KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil",
            "not", "or", "repeat", "return", "then", "true", "until", "while"}


def declarations(code):
    """Token index -> (name, kind) for each declaration among one file's tokens (comments removed)."""
    out, n, match = {}, len(code), check.pairs(code)

    def op(i, *texts):
        return 0 <= i < n and code[i].kind == "op" and code[i].text in texts

    def name(i):
        return 0 <= i < n and code[i].kind == "name" and code[i].text not in KEYWORDS

    def word(i, text):
        return 0 <= i < n and code[i].kind == "name" and code[i].text == text

    def entries(opening):
        """(key, value) token indexes of a table constructor's own entries: name = or ["text"] =."""
        i, close = opening + 1, match.get(opening, n)
        while i < close:
            if op(i - 1, "{", ",", ";"):
                if name(i) and op(i + 1, "="):
                    yield i, i + 2
                elif op(i, "[") and code[i + 1].kind == "string" and op(i + 2, "]") and op(i + 3, "="):
                    yield i + 1, i + 4
            i = match[i] + 1 if i in match and op(i, "{", "(", "[") else i + 1

    def key(i):
        return check.string_value(code[i]) if code[i].kind == "string" else code[i].text

    hooks = []   # (first, last) token of each table assigned under .Test
    for i, t in enumerate(code):
        if word(i, "function") and name(i + 1):
            j = i + 1
            while op(j + 1, ".", ":") and name(j + 2):
                j += 2
            if j > i + 1 and op(j + 1, "(") and not any(word(k, "Test") for k in range(i + 1, j)):
                out[j] = (code[j].text, "function")
        elif name(i) and op(i + 1, "=") and word(i + 2, "function") and op(i - 1, ".", "{", ",", ";") \
                and not word(i - 2, "Test"):
            out[i] = (t.text, "function")
        if name(i) and t.text in ADDON and not op(i - 1, ".", ":"):
            j = i
            while op(j + 1, ".") and name(j + 2):
                j += 2
            chain = {code[k].text for k in range(i, j + 1, 2)}
            if j > i and op(j + 1, "=") and op(j + 2, "{"):
                if "Test" in chain:
                    hooks.append((j + 2, match.get(j + 2, n)))
                elif "db" not in chain:
                    for k, v in entries(j + 2):
                        if word(v, "function"):
                            out[k] = (key(k), "function")
                        elif name(v) and op(v + 1, ",", ";", "}"):
                            out[k] = (key(k), "field")
        if name(i) and t.text in DEFAULTS:
            if op(i + 1, "=") and op(i + 2, "{"):
                for k, _ in entries(i + 2):
                    out[k] = (key(k), "default")
            elif op(i + 1, ".") and name(i + 2) and op(i + 3, "="):
                out[i + 2] = (code[i + 2].text, "default")
            elif op(i + 1, "[") and code[i + 2].kind == "string" and op(i + 3, "]") and op(i + 4, "="):
                out[i + 2] = (key(i + 2), "default")
        if op(i, "{") and i + 3 < n and code[i + 1].kind == "string" and op(i + 2, ",") \
                and code[i + 3].kind == "string" and key(i + 3) in STORED:
            out[i + 1] = (key(i + 1), "setting")
    return {i: d for i, d in out.items()
            if d[0] != d[0].upper() and not any(first < i < last for first, last in hooks)}


def find(shipped, tests):
    """Unread declarations of the shipped files ({name: text}): (kind, name, file, line, tests only),
    sorted. tests ({name: text}) only decide the last field."""
    declared, read = [], {}
    for where, files in (("shipped", shipped), ("tests", tests)):
        for file, text in files.items():
            code = [t for t in check.tokens(text) if t.kind != "comment"]
            own = declarations(code) if where == "shipped" else {}
            for i, t in enumerate(code):
                if i in own:
                    declared.append((own[i][1], own[i][0], file, t.line))
                elif t.kind in ("name", "string"):
                    value = check.string_value(t) if t.kind == "string" else t.text
                    read.setdefault(value, set()).add(where)
    return sorted({(kind, name, file, line, "tests" in read.get(name, ()))
                   for kind, name, file, line in declared if "shipped" not in read.get(name, ())})


def main():
    shipped = {p.relative_to(check.ROOT).as_posix(): p.read_text(encoding="utf-8") for p in check.addon_files()}
    tests = {p.name: p.read_text(encoding="utf-8") for p in sorted((check.ROOT / "tests").glob("*.lua"))}
    found = find(shipped, tests)
    for kind, name, file, line, tests_only in found:
        print("%-8s %s:%d %s%s" % (kind, file, line, name, " (tests only)" if tests_only else ""))
    print("%d candidates in %d files; a key built at run time or read from outside looks unread here" % (len(found), len(shipped)))


if __name__ == "__main__":
    main()
