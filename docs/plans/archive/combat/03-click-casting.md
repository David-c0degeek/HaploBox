# 03 - Click-Casting

## Goal
Click-casting on HaploBox frames only (team frame, healer frame; D003): a mouse button with optional modifiers casts a chosen spell or macro on that row's unit. One click is one cast. Clique keeps Blizzard frames.

## Integration analysis
- Existing code: Party.lua rows and pet bars (SecureUnitButtonTemplate, type1 target, listed in ClickCastFrames for Clique), RowHooks create, HB.AllPartyRows, module and slash framework, Dispels' combat-queue pattern.
- Compared: Clique (all rights reserved, ideas only): binding list with button+modifier+action, frame registration through ClickCastFrames, Blizzard conflict warnings; EllesmereUI RaidFrames ClickCast (ideas only): header-wrapped hover-cast. Chosen: Clique's model (attributes on registered frames) limited to HaploBox's own frames, with Clique's own interop contract for hand-over; no hover-cast (not asked).
- Reused: Party rows and pet bars, RowHooks, the module switch, slash registration, per-character storage (new HaploBoxCharDB). Not duplicated: no second row set; Party's Clique registration goes through one helper.
- New: ClickCast.lua (module "clickcast").
- Fit: one click = one cast; switchable; secure changes out of combat; Blizzard bindings untouched.
- Risks: PM-5..PM-7 in pre-mortem.md.

## Boxes
- [x] **03.1** (product-owner) Choose the binding set to start with and how to edit it (per role profile or per toon).
- [x] **03.2** (agent) Click-cast engine: bindings applied as secure attributes out of combat on HaploBox rows; HaploBox frames stop registering with Clique while this module is on; conflicts with Blizzard click bindings reported; tests including cold load.
- [x] **03.3** (agent) Binding editor in the options window (mouse button, modifiers, spell or macro), saved per character (D012); tests.
- [x] **03.4** (product-owner) In game: the healer heals and removes effects by clicking the healer frame, in combat.
- [x] **03.5** (agent) Click-casting also on Blizzard's unit frames while Clique is not loaded (D017): player, pet, target, target of target, focus, party (pool and Classic names) and compact party/raid frames, discovered also when the game sets them up later; earlier values restored on release unless another writer changed them; switchable; tests.
- [x] **03.6** (product-owner) In game with Clique switched off: a binding casts from the player, target, focus, party and raid frames (also a raid frame that appears in combat, after combat); Menu on a modified click opens the menu there; the plain left and right clicks still target and open the menu. Then decide whether Clique can be switched off for good (G.2).

## Hindsight checkpoint
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

### Captain Hindsight (2026-12-04)
- **Keep:** one apply function for every row, pet tile and Blizzard frame, out of combat, queued in combat; HaploBox frames leave ClickCastFrames while the module is on and come back when it is off; plain left and right clicks keep targeting and the menu; Blizzard frames keep their earlier values and get them back on release unless another writer changed them; binding from the spellbook with a side panel.
- **Fix before closing:** README said Blizzard-frame click-casting was not yet checked in game; that sentence is gone. Tests 736/736 at 39e52c0.
- **Record:** 03.6 passed (owner 2026-12-04: click-casting on Blizzard's frames approved in game). Owner earlier: Clique can go (G.2 is the owner's switch-off). PM-5 to PM-7 calibrated.
- **Risk:** a raid frame first made in combat gets its bindings after combat (the game forbids earlier); accepted in 03.6.
- **Verdict:** CLOSE.

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-02 · slice 1 · 03.1 · owner: start with no bindings (left still targets), saved per character, on team rows and pet bars (the decurse bar keeps its fixed cures). Pre-mortem PM-5..PM-7 added.
- 2026-12-02 · slice 2 · 03.2 · ClickCast.lua (module clickcast): per-character binding list (spell or macro, button 1-5, alt/ctrl/shift), applied out of combat to team rows and pet bars, Clique hand-over both ways with the AnyUp baseline, combat queue, rows made later, Blizzard click-binding conflicts named; /hb click; README and design notes. Tests 477/477 (16 new). The options-window editor is 03.3.
- 2026-12-02 · slice 3 · 03.2 · review round 1: interaction bindings count only when GetEffectiveInteractionButton remaps the click (None ignored, own wording); the highlight event reads its one payload and checks only on close; clear and list in combat report the wait; README says a macro follows its own targeting. Tests 480/480.
- 2026-12-02 · slice 4 · 03.3 · settings editor on the click-casting page: pick and remove, button/modifier/spell-or-macro pickers, text and Add (replaces the same button+modifiers), reasons for refusals, combat wait, Blizzard conflict marks; Options.lua gained a "custom" item kind for a part's own block. Tests 481/481 (1 new; the settings-registry test skips custom blocks, which save nothing themselves).
- 2026-12-02 · slice 5 · 03.3 · review round 1: the dropdown's closed label reads its current labels (Widgets.lua); the editor refreshes from the apply itself, so "after combat" goes at once; Blizzard's mark comes before a shortened binding text. Tests 482/482.
- 2026-12-03 · owner feedback · 03.3 · binding mode from the spellbook (ClickBind.lua, part of click-casting): a Click-cast button on the spellbook, /hb bind and a settings button; hover a spell and click with the wanted button and keys to bind, the same again removes; labels on each spell; our own layer over the paged spells (wheel and keys pass through), tooltip kept; passive, unlearned and other-spec spells skipped; out of combat only, ends on combat or when the spellbook closes. Tests 580/580 (7 new). Live check in 03.4.
- 2026-12-03 · owner feedback · 03.3 · review round 1: click targets of ours only over the castable spells of the page (the holder takes no mouse, so the page buttons and the rest of the spellbook stay the game's); tooltips on enter; a never-loaded spellbook is loaded with PlayerSpellsFrame_LoadUI, then opened, and the mode starts only when the page can be read. Tests 582/582.
- 2026-12-03 · owner feedback · 03.3 · review round 2: a click or tooltip reads the spell of its item frame again (the game reuses item frames in place); a target whose item is gone or no longer castable binds nothing and the targets are rebuilt; also rebuilt on SPELLS_CHANGED and when the page's data provider is set or removed. Tests 584/584.
- 2026-12-03 · owner check + feedback · 03.2-03.4 · owner: click-casting from the spellbook works in combat ("very unintuitive setup though, took me a moment to find the button"). 03.2, 03.3 ticked. Then: Target binding kind (macro /target [@mouseover,exists], since the game suppresses target/menu types without its own interaction binding) with a Target tile in the spellbook mode; rows and pet bars open the unit menu on right click by default (game interaction); the spellbook button reads "HaploBox click-cast" with a tooltip, and the first spellbook open with no bindings prints where it is (once per character). 03.4 stays open for the live Target check (rows and pet bars) and the right-click menu. Tests 587/587.
- 2026-12-03 · owner feedback · 03.3 · "still hard to see, messy": nothing of ours over the spellbook's title or tabs any more; the entry button and a side panel (title, Done, instructions, Target tile, bindings list capped at 12 lines) dock beside the spellbook on the side with room, clamped to the screen. Team frame and decurse bar: a row/column switch clears the secure children's anchors first (the game's header keeps the old one, which drew a diagonal staircase). Tests 592/592.
- 2026-12-03 · owner check · 03.4 · owner played a dungeon: "all seems good"; box ticked.
- 2026-12-03 · slice 4 · 03.5, 03.6 · owner: Blizzard frames had no click-casting and Clique can go. Blizzard frames bound with saved-value restore, CompactUnitFrame_SetUnit hook, party pool hooks, Clique-late release, setting clickBlizzard. Tests 637/637. 03.6 owner check open.
- 2026-12-04 · owner check · 03.6 · owner: click-casting on Blizzard's frames works in game; box ticked. Captain Hindsight CLOSE.
