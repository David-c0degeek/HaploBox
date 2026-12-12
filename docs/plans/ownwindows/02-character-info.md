# 02 - Character window: reputation, skills, currency, PvP, statistics

## Goal
HaploBox's own character window with its information tabs: reputation, skills, currency, PvP rank and statistics. The gear tab comes in subject 04; until then its page has the "game window" button.

## Integration analysis
- **Kits:** the window shell and tree list from 01; HB.Style; HB.UI.
- **The game's character window:** `ToggleCharacter(tab)` is called by key bindings and the micro button.
  - Its show and hide side effects: numeric text on the PlayerFrame and PetFrame bars, the `CharacterFrame.Show/Hide` EventRegistry events, the micro button state.
  - Each is copied or recorded as not needed, with the reason (do the HaploBox unit frames use the PlayerFrame text?).
- **HaploBox parts:** DataBars (the watched faction) reads reputation; the reputation tab's "watch" sets it through the game function.
- **Window look:** the CharacterFrame spec holds only the shell (edge, title, close, side tabs) and serves every tab. It retires when this subject and 04 are both done (plan §6.29); this subject removes no Window look entry.
- **Risks:** PM-1 (takeover through `ToggleCharacter`), PM-3, PM-4.

## Boxes
- [ ] **02.1** (agent) Character window shell, with the part's override key bindings (D007: set out of combat, to our window): tabs; title (name, level, class); the square portrait in the HaploBox look, from HB.Kit.Portrait in a square frame with our edge (owner, Window look D005: "would like to see the square portrait in HaploBox style"); the side effects listed in the Integration analysis; the "game window" button on the gear tab until subject 04.
- [ ] **02.2** (agent) Reputation tab: faction tree with headers, sort, legacy reputations, friendship, paragon and renown bars, at war, inactive, watch on the XP bar. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **02.3** (agent) Skills tab: skill lines with rank bars and the detail line. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **02.4** (agent) Currency tab: the currency tree, filter, show on backpack, mark unused, link; the transfer opens the game's own transfer menu. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **02.5** (agent) PvP rank and statistics tabs, read-only. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **02.6** (product-owner) In game: C and the micro button open ours on every tab, with the square HaploBox portrait. Each tab matches the game's data (compare with the game window button). Watching a faction moves the XP bar. Combat works. No taint (manual-actions.md 02.6).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
