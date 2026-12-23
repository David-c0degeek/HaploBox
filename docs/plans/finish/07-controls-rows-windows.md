# 07 - Finish: Control States, Team Rows And Bars, Window Edges

Lead: Codex. Carries the styling pass of Roundoff 08 if the owner agrees (00.2); if not, 07.1 is not asked here and Roundoff 08.2 is read instead. Only rows the owner marked with yes are built; the others are recorded as kept.

## Goal
The same state looks the same in every HaploBox window, like rows line up, and window edges, titles and close buttons follow one rule per window family, in today's style. Complete when nothing essential disappears at follower size.

## Integration analysis
- **Existing:** all colours, fonts and borders come from Style.lua, Widgets.lua and Skins.lua. docs/plans/roundoff/styling-list.md lists every frame and what is uneven (A1 to A9 across frames, B rows per frame), read from the code on 2026-12-23 and waiting for the owner's marks. A first round on settings, follower tiles, guide rows, meters, scroll arrows and unit frame edges was done on 2026-12-17 and 2026-12-18.
- **Found beyond the list (Codex):** Widgets.lua:53-66 dims disabled buttons but gives hover and highlight the same treatment; Skins.lua:79-105 paints hover and selection alike on skinned controls; SpellbookPages.lua:114-118 uses the game's tab edge and hover art beside Skins/Spells.lua:1-5, which keeps the surrounding page on purpose.
- **Preserve:** status, class, quality, quest and warning colours; font and accent choices; hit areas; deliberate slim headers; secure handling on trade and bank buttons.
- **Reuse:** the existing selected markers and disabled treatment; HB.Style.Text; S.Border and S.Thick. No new widget kit, no theme setting.
- **Three cached references** to the colour table (UnitFrames.lua:15, DataBars.lua:28, Party.lua:108): values change in place, the table is never swapped.

## Acceptance and order (Codex)

1. The owner's marks come first (07.1). Map A1 to A9 and the selected frame rows to shared fixes or deliberate local exceptions. Apply Style, Widgets and Skins first. Use tests/test_widgets.lua and tests/test_skins.lua for transitions. On Main: select one tab and hover another, press, disable, re-enable, leave and reopen. Selection stays distinct, disabled controls are legible and inactive, and the trade conjure and Give buttons look related without changing secure behaviour.
2. Check B1 to B9 on one team tile, then on like rows. Show following, paused and broken, long names, cast progress, dispel and aura timers. On the follower, state is identified without colour alone, and labels, values and icon edges read together. No delayed bar updates.
3. Sweep the selected windows, especially B15, B19 to B21, B25 to B27, B37 and B38. Main: open bags and bank, a menu and a prompt; exercise close and Escape in order. Follower: inspect the busiest title, the close target, the scroll end, empty and error states, tooltip and prompt overlap. Preserve deliberate slim headers. Record each row once.

One acceptance record covers 06, 07 and 08 together, with matching before and after views at the real Main and small follower sizes. It is subject 11, so that no subject waits on itself.

## Boxes
- [x] **07.1** (product-owner) Mark docs/plans/roundoff/styling-list.md: yes, no or a remark per row, part A first; screenshots of what bothers you most. Also: do you want search ranking and a destination mark in settings (08.1)? This is Roundoff 08.2. **Answer 2026-12-23 (D008): part A, all nine as proposed; part B follows part A, anything beyond is asked per frame when reached; B10 yes; search ranking and destination mark yes.**
- [x] **07.2** (agent) **Done.** The marks mapped: each accepted row to a shared rule in Style, Widgets or Skins, or to a named local exception. Recorded once in styling-list.md.
- [ ] **07.3** (agent) Control states: hover, pressed, selected, disabled and focus distinct on our widgets and on skinned controls; a selected tab stays marked while another is hovered. Tests in test_widgets.lua and test_skins.lua. Approved as far as A1 to A9 cover it; a state look that none of them covers is shown to the owner on one control first.
- [ ] **07.4** (agent) The shared rules of part A that were accepted: titles, outline rule, one set of text colours, insets, close buttons, button heights, backgrounds, icon edge, layers.
- [ ] **07.5** (agent) Team tile and like rows: alignment of name, glyph, value and icon edge; following, paused and broken differ by glyph or text as well as tint. Only what A2, A3, A7 and A8 cover is approved. A new status glyph, a moved or resized row part, or any other change beyond part A is asked per frame before it is built.
- [ ] **07.6** (agent) The selected windows of item 3, each row recorded once. Each window changes only where an accepted part A rule applies; anything beyond is asked per frame.
- [ ] **07.7** (agent) One or two look rules as tests (no typed-in text colours outside Style; no control built outside the kit), with a list of allowed exceptions.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 07.1. The owner's marks are in styling-list.md (A1 to A9 and B10: yes).
- 2026-12-23, slice 2: 07.2. The accepted rows A1 to A9 and B10 are mapped in docs/plans/roundoff/styling-list.md, section D: per row the shared rule, where it lives (Style.lua, Widgets.lua, Unlock.lua; most exist already), the frames that change, and what stays on purpose. Read from the code by search (title, text, close button and button callers; the local colour tables; edge-space numbers; layers). The look lead decided the two open look choices the same day: the one set's yellow and grey are the style's own gold and dim grey (A3), and an icon's neutral edge is black (A8). Where A5 or A6 draws a control smaller than today, the area that takes the click is not made smaller. No code changed.
- 2026-12-23, slice 3: 07.3, the sample only. None of A1 to A9 is about states, so the state looks are new and the owner sees them on one control first. The look lead agreed the table: the lighter fill means the mouse is here, the darker fill and accent edge mean held down, accent edge and text mean chosen, dim text at full strength means disabled; hover and chosen combine. Built as one row on the settings' Look page, "Control states (sample)": Normal (hover and hold it), Selected, Disabled, and Today in the look every other button keeps. The sample buttons do nothing and save nothing. No other control changed. Temporary: on the owner's yes the table becomes the kit's only paint and the row, `UI.StateSample` and its test go in the same commit. Notes for that roll-out, from the look lead: a tab the game selects is disabled by the game (SharedUIPanelTemplates.lua:633), so a selected tab keeps its accent edge while disabled and loses it when deselected; a button with only a glyph needs more than dim text to read as disabled; tab footer fills, the game's own text and the spellbook's tab art stay. Test: tests/test_widgets.lua, each state's fill, edge and text, press over hover and release, a selected one while another is hovered, disable and hide while pressed, today's button unchanged. Checks: lint 0 warnings, 2357 of 2357 behaviour tests passed. 07.3 stays open on manual action 07.3.
