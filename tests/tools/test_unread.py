"""Self-test of tools/unread.py on small made-up files (tests/run.py runs it)."""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parents[2] / "tools"))
import unread  # noqa: E402

MODULE = """
local M = HB.NewModule("vendor", {
	defaults = { sellGrey = true, repair = true, keepList = "" },
	options = { vendor = {
		{ "sellGrey", "toggle", "Sell grey items" },
		{ "repair", "toggle", "Repair" },
		{ "clearList", "action", "Clear" },
	} },
})
if HB.db.repair then M.go() end
HB.Vendor = { TrainAll = trainAll, Shown = function() return true end, limit = 5, label = "x" }
HB.db.vendorLast = { soldAt = now, kept = count }
HB.Test.Fixture = { HiddenTest = function() end, serialize = serialize }
function HB.Used() end
function HB.Unused() end
function HB.Test.Window() end
function M:PLAYER_LOGIN() end
"""


def names(found):
    return [(kind, name, tests_only) for kind, name, _file, _line, tests_only in found]


def a_key_only_its_default_and_its_row_name_is_listed_for_both():
    found = names(unread.find({"Vendor.lua": MODULE, "Other.lua": "HB.Used()"}, {}))
    assert ("default", "sellGrey", False) in found and ("setting", "sellGrey", False) in found, found
    assert ("default", "keepList", False) in found, "a default nothing names again"
    assert not [f for f in found if f[1] == "repair"], "a key the code reads is not listed"
    assert not [f for f in found if f[1] == "clearList"], "a row that stores nothing is no setting"


def functions_in_fields_are_listed_unless_read():
    found = names(unread.find({"Vendor.lua": MODULE, "Other.lua": "HB.Used()"}, {}))
    assert ("field", "TrainAll", False) in found and ("function", "Shown", False) in found, found
    assert ("function", "Unused", False) in found
    assert not [f for f in found if f[1] in ("Used", "Window", "PLAYER_LOGIN", "go")], found
    assert not [f for f in found if f[1] in ("limit", "label", "soldAt", "kept")], "data is no export: %r" % found
    assert not [f for f in found if f[1] in ("HiddenTest", "serialize")], "a test hook table's entries: %r" % found


def a_name_only_the_tests_read_is_marked():
    found = names(unread.find({"Vendor.lua": MODULE}, {"test_vendor.lua": 'HB.Unused() eq(HB.db.sellGrey, true)'}))
    assert ("function", "Unused", True) in found and ("default", "sellGrey", True) in found, found
    assert ("field", "TrainAll", False) in found, "still unread by anything"


def a_line_number_and_a_string_read_count():
    found = unread.find({"A.lua": "\n\nfunction HB.Late() end\nlocal defaults = { a = 1, b = 2 }\nlocal k = db['a']"}, {})
    assert ("function", "Late", "A.lua", 3, False) in found, found
    assert [f[1] for f in found if f[0] == "default"] == ["b"], "a key named as a string is read"


def main():
    bad = 0
    for check in (a_key_only_its_default_and_its_row_name_is_listed_for_both, functions_in_fields_are_listed_unless_read,
                  a_name_only_the_tests_read_is_marked, a_line_number_and_a_string_read_count):
        try:
            check()
            print("ok   unread names: " + check.__name__)
        except Exception as e:
            print("FAIL unread names: %s: %r" % (check.__name__, e))
            bad += 1
    return bad


if __name__ == "__main__":
    sys.exit(main())
