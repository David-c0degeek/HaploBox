# 07 - Quest Windows In The HaploBox Look

> SCOPED (D001, owner 2026-12-09); boxes written in 00.8.

## Goal
The game's own quest windows in the HaploBox look: quest log, quest and gossip dialogs, and the Legacy window (no Legacy view of HaploBox's own: the game's window is enough, D001). Every other game window waits for the new window-look plan (D004).

## Integration analysis
Seeds from research (§2, §6): HB.Style (colours, fonts, borders) and the existing skins (chat, bags, tooltips); Gossip.lua; the Blizzard quest, gossip and Legacy frames in the forever UI source; skin without moving secure frames or replacing their scripts (taint). LegacyTracker index entry only, source never opened.

## Boxes
- [x] **07.1** (agent) Pre-mortem for styling game windows: PM-* risks with Plan refs (taint from touching Blizzard frames, a skin lost on a client update, the Legacy window loading on demand).
- [x] **07.2** (agent) A skin helper for a game window: HaploBox border, colours and fonts on a Blizzard frame without replacing its scripts, moving it or touching secure children; one helper the later window-look plan reuses (docs/code-rules.md). Tests: skinned once, part off leaves the frame untouched.
- [x] **07.3** (agent) Quest log, quest and gossip dialogs and the Legacy window (on its load) skinned; its own switch. Harness: stubs for QuestFrame, GossipFrame, the quest log frame and Blizzard_LegacySystem loading.
- [x] **07.4** (product-owner) In game: each window looks right, works in and out of combat, no blocked action. (The quest log beside the world map is no longer skinned here, 2026-12-11.)

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (touched-files scope, caller searches repo-wide), 2026-12-10: WindowSkin.lua, Gossip.lua: `alphaOf`, `AnchorSafe` and Gossip's `none` use `HB.Call`; `AnchorSafe` now answers false for a frame that is not there (the spells window before it loads raised an error; test added, it failed before the fix).
- [x] Captain Hindsight review recorded (below)
- [x] Verdict is `CLOSE`

**Keep:** all-or-nothing skinning that never moves a window or writes on it.
**Fix before closing:** none.
**Record:** lesson: a guard helper takes nil too (AnchorSafe(nil) raised for a game window not yet loaded).
**Risk:** windows in combat unproven in game.
**Verdict:** CLOSE (2026-12-11: owner check 07.4 "good"; the quest log beside the world map moved to the window look plan).

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-09, 1, 07.1: pre-mortem PM-11 (taint from the panels and the quest log in the world map), PM-12 (a skin on a changed layout), PM-13 (the load-on-demand Legacy window) with guardrails and Plan refs 07.2-07.4, from the Forever UI source (camelot loads the mainline quest, gossip and quest map frames; LegacySystemFrame LoadOnDemand behind a renown gate). Doc only.
- 2026-12-09, 2, 07.2: WindowSkin.lua: HB.WindowSkin.Apply(frame, spec) / Remove(frame); required art, alphas and the secret-aspect check read before any change; own decoration created hidden, placed and bordered in pcall; fades with put-back on any refusal; one OnShow hook re-fades after a repaint, or puts everything back when refused; optional title font left native when refused; state in a weak table of ours. No caller yet: the quest windows part (07.3) is the first. code-rules row. Tests 5; 1475/1475, lint 0.
- 2026-12-09, 3, 07.2: review round 1: every Apply and every repaint puts the old skin back and reads everything again (replaced art, a window turned secret); hook, decoration creation and hide guarded, state on only after the whole setup; tests for replaced art, a newly secret window, a refused hook (a later Apply gets it) and a refused decoration. 1477/1477, lint 0.
- 2026-12-09, 4, 07.2: review round 2: putting back only touches art still at our alpha 0 and a title still in our font, so a value the game set since stays and becomes the next baseline; a SetFont that returns false counts as refused. Tests for a repainted alpha, a new title font, and a SetFont saying no. 1478/1478, lint 0.
- 2026-12-09, 5, 07.3: QuestWindows.lua (module questwindows, off by default until 07.4): QuestFrame, GossipFrame, QuestLogPopupDetailFrame (window art faded, parchment kept), QuestMapFrame (its own edge art only, nothing of WorldMapFrame), LegacySystemFrame at enable when already loaded or on its ADDON_LOADED, never loaded by us; StyleChanged repaints. HB.WindowSkin.Remove removed (no caller: the switch applies at /reload); its tests now put back through a window turning secret. README part row and paragraph. Tests 7; 1488/1488, lint 0.
- 2026-12-09, 6, 07.3: review round 1: the quest log's edge paths follow the game's nesting (QuestsFrame.ScrollFrame.BorderFrame, QuestsFrame.DetailsFrame.BorderFrame); a quest opened from the log keeps its Bg, the quest parchment (its own spec); fixtures mirror the game's layout. 1488/1488, lint 0.
- 2026-12-11, 7, 07.4 finding (owner screenshots: with the part on, the quest log beside the world map lost its edge while the map's border stayed, leaving a floating box): QuestMapFrame leaves QuestWindows (its spec, the WINDOWS row, the contract symbol); the quest log keeps the game's look and is skinned with the world map in the window look plan (subject 04). Test: on, the quest log and the map untouched. 07.4 stays open for the dialogs, a quest opened from the log and the Legacy window.
