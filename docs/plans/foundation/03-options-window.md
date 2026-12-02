# 03 — Options window

## Goal
An EllesmereUI-style options window used from the start for every HaploBox setting: a sidebar of module groups with an enable state per module, one page per module built from the module's own settings items, search across all settings, styled with the kit. The Blizzard Settings entry and /hb options open it. The quick settings popup stays.

## Integration analysis
Existing: Options.lua drew one canvas inside the Blizzard Settings panel: section nav (SECTIONS shells plus module items merged in at build time), item kinds toggle/cycle/scale/text/action with who labels, refreshers and views, a Modules section of switches, and the quick settings popup (QUICK keys through findItem). Kept: the item kinds and control(), the who labels, HB.SetOption as the one setter, views/refreshers, the quick popup and its keys, HB.OpenOptions as the entry point. Replaced: the canvas pages and the merge of module items into shared sections. References (ideas only): EllesmereUI's standalone window with a sidebar of module groups, a per-module enable state, header search and cached pages; Leatrix Plus also uses its own panel; Bagnon uses AceConfig in Blizzard Settings. Chosen: EllesmereUI's shape at HaploBox size: a 760x560 window (UIParent, DIALOG, dragged by its header, Esc closes), sidebar General (core pages) + Parts (one per module, registry order), pages built on first show and cached. Section shells without items of their own only name and order module settings, shown as sub-headings on the module page, walked in SECTIONS order for a deterministic order. Old section ids stay as aliases (frame -> teamframe, follow -> alerts, nodes -> modules while that part is off) so /hb options frame and the quick popup's button still land on the same settings (codex #47). No slider, dropdown or colour widget: no setting needs one (YAGNI). The Blizzard Settings entry is a small canvas with one button that opens the window.

## Boxes
- [x] **03.1** (agent) Integration analysis and widget list (reuse Options.lua item kinds; add slider, dropdown, colour only when a setting needs them).
- [x] **03.2** (agent) Window with sidebar, module pages from the registry, enable toggles with /reload prompt, styled with the kit; tests for page building and that every setting reachable today is reachable in the window.
- [x] **03.3** (agent) Search across all settings; tests.
- [x] **03.4** (agent) Blizzard Settings entry, /hb options [module] and the quick popup open or share the same data; old settings page removed only when nothing is lost.
- [x] **03.5** (agent) README options section and screenshots list updated.
- [ ] **03.6** (product-owner) In game: every setting found and working; look matches the style kit.

## Hindsight checkpoint
> Run after all boxes are complete, before marking the subject DONE in §5, with the plan's Captain Hindsight prompt. Sections: Keep; Fix before closing; Record; Risk; Verdict.

- [ ] Captain Hindsight review recorded
- [ ] Verdict is `CLOSE`

## Progress log
> One line per slice: date · slice number · box IDs · what shipped · how verified · checkpoint commit/push status.
- 2026-12-02 · slice 1 · 03.1-03.5 · Own settings window (sidebar General + Parts, module pages with switch and sub-headed settings, search over label/help/page, old section aliases, Blizzard Settings button), ammoLow moved to Group & loot, README settings text and page references updated; no screenshots list exists for the options window (n/a) · tests 364/364, mutation checks of aliases, help search, off-module pages and the Blizzard button each fail one test · codex #49 REVISE: all results listed (no cap) and a later result clicked in the test, search covers part names (also when off) and the Team & roles actions, the sidebar scrolls (test with 30 extra parts) · 365/365 · pending review
- 2026-12-02 · slice 2 · 03.6 feedback · Owner: sidebar text overlapped (fixed: one-line labels, full name on hover, ffc68ed), and the window looked plain next to EllesmereUI. New widget kit Widgets.lua (flat buttons, on/off switches, dropdowns for choices, flat input boxes with a hint, thin scroll bars, section headers); setting rows with the label left and the control right; sidebar with accent bar, part dots and a Reload UI footer; quick popup uses the same widgets · 371/371 tests, dropdown-close mutation fails its test · pending review
