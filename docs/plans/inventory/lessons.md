# Lessons (Inventory plan run notes)

Append as they happen. Durable ones move to the roadmap's Program lessons at the gate.
- 2026-12-04 · Two leftovers the owner was asked to decide on had already been removed by the last commit; the question came from an audit file, not the tree. Check the current tree before asking the owner about an audit item. (subject 00)
- 2026-12-04 · Moving code between files turned two file-locals into nil globals, and lint stayed green because .luacheckrc ignores all globals (the game has thousands). Only the behaviour tests caught it. A lint rule that flags undefined lowercase globals would catch the next one. (subject 04)
- 2026-12-04 · The plan and AGENTS.md say the game loads the D:/repos/HaploBox checkout; the game's AddOns/HaploBox is a junction to HaploBox-dev, so every /reload runs the all-in-one working tree, uncommitted edits included. Check the junction target before naming which build wrote saved data. (subject 05)
- 2026-12-04 · dotnet format on Windows writes CRLF by default while the repository keeps LF, so it reported line-end findings that git would undo; desk/.editorconfig now sets end_of_line = lf. Pin line ends before adding a formatter check. Desk's desktop self-test groups also fail on a live desktop, so compare against HEAD before blaming a change. (subject 06)
