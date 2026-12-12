# 08 - Small windows: macros, item text, dressing room, game menu

## Goal
Own windows for the macro editor, books and letters (item text), the dressing room and the game menu.

## Integration analysis
- **Macros:** our edit box takes the text the game inserts into MacroFrameText (shift-click of a spell or item). SpellMacros.lua writes macros through the game functions and must keep working.
- **Dressing room:** about 40 callers of the `DressUp*` globals; hook them, never redefine them. Uses the model kit (04.1).
- **Game menu:** Logout and Quit may only work from game code. A probe first; buttons we cannot call open the game's menu.
- **Risks:** PM-1, PM-3, PM-4.

## Boxes
- [ ] **08.1** (agent) Macro window: general and character macros, icon picker, edit, the game's insert into the macro text. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **08.2** (agent) Item text window: pages, material, next and previous. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **08.3** (agent) Dressing room: try on items and links, reset, undress, link. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **08.4** (agent) Game menu: our list of entries; a probe decides which game actions it may call itself. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **08.5** (product-owner) In game: each window opens as ours from every entry point and works. No taint (manual-actions.md 08.5).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
