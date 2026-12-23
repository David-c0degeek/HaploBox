# 06 - Finish: Action, Stance, Pet And Vehicle Buttons

Lead: Codex. Styling-list B10: the most visible gap in the look. The owner marked B10 with yes on 2026-12-23 (D008): one sample row first, the owner's check in combat, then the other bars. Proc glow and attack flash are selected too (D009, 06.5).

## Goal
The buttons of the action, stance, pet and vehicle bars wear HaploBox's flat style around the spell icon, and every state reads at a glance at Main and at follower size. Secure behaviour, hit areas, keys and paging do not change.

## Integration analysis
- **Existing:** ActionBars.lua builds its own secure buttons from the game's base template (50-57), paints cooldown, usable, range and checked states with secret guards (203-258) and writes only numbers and key texts in HaploBox's look (292). Style.lua and Widgets.lua hold the edge, background and text helpers; Glow/Effects.lua holds the glow kinds.
- **Preserve:** keys through override clicks; paging in the secure snippet; hit rectangles; drag and drop; the auto self-cast snippet; the vehicle exit.
- **Reuse:** S.Border, the icon edge of styling-list A8 once 07 settles it, HB.Style.Text for key and count; Glow/Effects only if 09 selects proc glow.
- **Coordinate:** 02.2 (range switch) and 05.5 (paging) touch the same file; each stays its own commit and test, and 02.2 has its outcome before 06.2 starts. 04.5 changes the paint path after this subject.
- **Risk:** a texture or region change on a secure button in combat. Hence 06.1.

## Acceptance and order (Codex)

1. Record the B10 baseline and run the secure-button pre-mortem. Check template ownership, regions and combat restrictions. Keep keys, paging, hit rectangles, drag behaviour and secure handlers. Coordinate with S1 and any selected B8 so range and paging changes remain separately testable.
2. Finish one ordinary action row using the existing edge, background and text helpers. Show empty, ready, hover, pressed, active, cooldown, unusable and out of range. Verify that transitions back to ready leave no stale tint or count. Preserve existing signals. Add proc glow or attack flash only by explicit selection.
3. Apply to stance, pet and vehicle where each state exists. Exercise stance swaps, pet changes and vehicle entry and exit. Extend tests/test_action_bars.lua for state restoration and unchanged bindings and page behaviour. Run the project suite.
4. Main, in game: compare mouse and bound key, change page, check cooldown and range in combat, confirm no blocked actions. Small follower: distinguish active from hovered and empty from unusable; read key and count over a cooldown without hiding the spell. Record any character or vehicle case that was not available as pending.

A separate mock-up approval is not required. If the owner's marks leave a real design choice open, one representative row is shown before the treatment is repeated.

## Boxes
- [ ] **06.1** (agent) Baseline captures of today's bars; pre-mortem for restyling secure buttons, its predictions in pre-mortem.md with their boxes.
- [ ] **06.2** (agent) One ordinary action row finished: the game's surround gone, HaploBox's edge and background, the eight states of item 2 distinct. Tests: each state paints, and each returns to ready clean.
- [ ] **06.3** (product-owner) Look at that one row at Main and on a follower, in and out of combat, with the mouse and with keys. Say what reads wrong. Roll-out waits for this.
- [ ] **06.4** (agent) Stance, pet and vehicle bars, and the remaining action bars. Tests extended for state restoration and unchanged bindings and paging.
- [ ] **06.5** (agent) Proc glow and attack flash on action buttons, with a switch. Only on a yes for that row in 09.1 and only while this subject is being built; the menu says where a yes goes when it is not.
- [ ] **06.6** (product-owner) Item 4, the behaviour side: mouse and bound key, page change, cooldown and range in combat, stance, pet and vehicle, no blocked action. What was not available is named as pending. How it looks is judged once, in 11.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
