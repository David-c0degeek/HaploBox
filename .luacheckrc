-- Settings for the lint stage of tests/run.py (luacheck, https://github.com/lunarmodules/luacheck).
-- Globals are not checked: the game provides thousands of them. The checks that run are
-- the ones that catch drift: unused and unset locals, arguments and values, shadowed
-- locals, and unreachable code.
std = "lua51"
max_line_length = false
ignore = {
	"1",          -- globals (the game's API)
	"212/self",   -- methods and script handlers that do not use self
	"212/_.*",    -- an argument whose name starts with _ is unused on purpose
}
