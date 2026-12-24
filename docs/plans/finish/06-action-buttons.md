# 06 - Finish: Action, Stance, Pet And Vehicle Buttons

Lead: Codex. Styling-list B10: the most visible gap in the look. The owner marked B10 with yes on 2026-12-23 (D008): one sample row first, the owner's check in combat, then the other bars (that order is superseded by D011 of 2026-12-24: the look is accepted, the other bars are built first on the owner's "Build now", the check in combat follows on all bars). Proc glow and attack flash are selected too (D009, 06.5).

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

## Baseline of today's buttons (06.1, read from the code on 2026-12-23)

Read from ActionBars.lua and from the game's templates (Blizzard_ActionBar: Mainline/ActionButtonTemplate.xml, Mainline/ActionButtonOverrides.lua, Shared/ActionButton.lua, Shared/StanceBar.lua, Shared/PetActionBar.lua). Screen pictures are not part of it: the owner's before and after views are 11.1.

**What each kind is made of**

| Kind | Template | Art size | Who paints it |
|---|---|---|---|
| action (8 bars) | ActionButtonTemplate with SecureActionButtonTemplate | 45, scaled to 24, 30, 36, 42 or 48 (default 36) | HaploBox (paintAction and its parts) |
| stance | StanceButtonTemplate | 30, scaled | HaploBox (paintStance) |
| pet | PetActionButtonTemplate | 30, scaled | the game's own UpdateButtonState, called by paintPet; then the cooldown |
| vehicle exit | SmallActionButtonTemplate, not protected | 30, scaled | HaploBox (paintVehicle) |

A button is never sized: layoutBar scales it from the art size and places it by its top-left corner, 2 apart. What is set out of combat only (apply waits for the end of combat): scale, places, which buttons of a bar are in use, the keys, and the paging's setup (the page driver and its snippet). What changes in combat, by the game's secure code and not by ours: the main bar's page (the driver runs the snippet; our hook then lists the slots anew and repaints the bar) and whether a bar shows (each kind's visibility driver). The vehicle exit is not protected: paintVehicle shows and hides it in combat too.

**The game's surround on every button today** (all of it comes with the template; HaploBox adds none):
- the icon, cut to rounded corners by a mask (IconMask);
- the slot background (shown) and the slot art (hidden), because our buttons are on none of the game's bars: the game's art update takes its "no bar" branch;
- the frame round the icon (the normal texture, 51 by 51 on an action button, 35 on a small one, so it reaches past the button's edge), its pressed twin, the hover texture and the checked texture (the hover art, added to what is under it);
- the cooldown: on an action button 3 inside the icon on every side; on a small button (stance, pet, vehicle exit) the game moves it to 1.7 from the icon's top-left and 1 from its bottom-right (SmallActionButtonMixin_OnLoad). Both geometries stay as they are through the restyle;
- the text layer (key and count) on a level far above the button;
- on a pet button also the autocast overlay (shown when the action can autocast, lit when it is on) and the attack flash (the game's Flash texture, started for the active attack action): both are driven by the game's state update and stay the pet bar's own signals.

**The eight states today**

| State | What shows it today | Code |
|---|---|---|
| empty | icon hidden, the game's slot background and frame stay | paintAction |
| ready | icon at full colour inside the game's frame | paintTint |
| hover | the game's hover texture | template |
| pressed | the game's pressed texture | template |
| active | the game's checked texture (current action, auto-repeat, active stance, active pet action; half strength on the pet's attack) | paintChecked, paintStance, the game's pet update |
| cooldown | the game's dark sweep with its numbers | paintCooldown, setCooldown |
| unusable | icon grey (0.4) | paintTint, paintStance, the game's pet update |
| out of range | icon red (0.85, 0.2, 0.2) | paintTint |

The vehicle exit has one state more: an early landing asked on this flight shows checked and disabled until the flight ends (paintVehicle).

Usable, in range and active may be hidden by the game in combat; the tint and the check then stay as they were (paintTint, paintChecked). An empty slot hides the icon and does not reset its tint.

**HaploBox's own look on a button today:** only the texts (key, count, macro name: HaploBox's font, outlined, with a shadow).

**What the tests know:** tests/stubs.lua gives a button from these templates its icon, count, key, cooldown and name only. The game's art regions and its art update are not modelled, so no test today can see the surround.

## Boxes
- [x] **06.1** (agent) **Done.** Baseline captures of today's bars; pre-mortem for restyling secure buttons, its predictions in pre-mortem.md with their boxes. The baseline is the section above (from the code; the pictures are 11.1); the pre-mortem's verdict is PROCEED WITH GUARDRAILS, four predictions (PM-1 to PM-4), each owned by 06.2, 06.3, 06.4 or 06.6.
- [x] **06.2** (agent) **Done: the main bar.** One ordinary action row finished: the game's surround gone, HaploBox's edge and background, the eight states of item 2 distinct. Tests: each state paints, and each returns to ready clean. Guardrails from pre-mortem.md: the surround stays gone after the game's own art update (PM-1); no protected call while a state paints in combat (PM-2); a slot change while the game hides its values shows nothing of the action before (PM-3); scale, places, clicks and keys as before (PM-4).
- [ ] **06.3** (product-owner) **In part (2026-12-24). The look: "Main bar looks good"; every bar is to look the same, with the choice between this look and the bars as they were (D011). Still open: the check in combat, with mouse and keys, which was not reported. Asked whether the other bars may be built before it, the owner answered "Build now" (D011).** Look at that one row at Main and on a follower, in and out of combat, with the mouse and with keys. Say what reads wrong.
- [x] **06.4** (agent) **Built 2026-12-24; the owner's checks are 06.3 and 06.6.** Stance, pet and vehicle bars, and the remaining action bars, and one setting that chooses the look for all of them: HaploBox's or the game's button art (D011). Tests extended for state restoration and unchanged bindings and paging. From pre-mortem.md: the small buttons' own cooldown geometry, the pet's autocast overlay and attack flash through active, inactive and autocast changes, and the exit's checked and disabled early landing all behave as before (PM-1, PM-4).
- [x] **06.5** (agent) **Built; the owner's look is in 06.6.** Proc glow and attack flash on action buttons, with a switch. Only on a yes for that row in 09.1 and only while this subject is being built; the menu says where a yes goes when it is not.
- [ ] **06.6** (product-owner) Item 4, the behaviour side: mouse and bound key, page change, cooldown and range in combat, stance, pet and vehicle, no blocked action. What was not available is named as pending. How it looks is judged once, in 11.

## Hindsight checkpoint
- [ ] Sweep of the touched files: dead code, duplicates, stale comments
- [ ] Captain Hindsight review recorded, verdict `CLOSE`

## Progress log
- 2026-12-23, slice 1: 06.1. The baseline is read from the code and the game's templates; the pre-mortem (pre-mortem.md) keeps four predictions, each with its box. No code changed; `python tests/run.py` not run again (records only; last run after the last code change: lint 0 warnings, 2380 of 2380).
- 2026-12-23, slice 2: 06.2, in two commits. (1) Stale state (PM-3), for every action bar: a button remembers what it last painted (the slot, or none); when that differs, tint and check of before go before readable values are applied. Reproduced first (a page change with hidden values kept the old red; a refill kept the old grey, also after a usable event had repainted the empty slot: found in review); the same slot repainted with hidden values keeps what it shows, pinned. (2) The look, on the main bar only: the frame round the icon, the slot background and the slot art made see-through; the icon square (mask off, rim cut); HaploBox's edge and near-black fill inside the button's bounds; hover, pressed and active are the button's own state textures drawing flat fills (two new colour tokens and the accent), so mouse and key show alike and no code runs on a state change. Fitted after every scale change (the edge is one screen pixel at the button's scale) and on a style change (the accent). PM-1: the see-through regions survive the game's art update by themselves; the pressed fill is put back by a post-hook on that update; the test double now has the art regions and replays the client's update, out of combat and under the lock. PM-2: every call the look adds is on a region, or made where buttons are made and laid out (out of combat); the replay under the lock raises nothing. PM-4: scale, place, clicks, cooldown and icon anchors, and each kind's cast attributes are asserted unchanged. Touch point: contract action-button-art, pinned. Tests failed first; with the hook or the fit taken out they fail again. No switch: B10 is the owner's yes; if 06.3 says no, the look commit is reverted. Open for the owner (06.3): the cooldown sweep is 3 smaller than the square icon; the washes' strengths. `python tests/run.py` result in the review request.
- 2026-12-23, slice 3: 06.5 (D009). One setting, "Glow on a proc, flash on the attack button" (abSignals), off by default, on all action bars (not stance, pet or vehicle exit: the pet bar keeps the game's own attack flash). Read first in the client source: the game's bars show a proc alert for a spell, or a macro whose subtype is spell, on the two overlay glow events and from IsSpellOverlayed on a full update; they flash while attack and current, or auto-repeat, started and stopped by four events each from one value. HaploBox follows the same rules with two textures over the icon (gold wash that fades in and out; red wash at the game's 0.4 seconds), regions only, made when first shown, so nothing protected is touched in combat and nothing takes the mouse; the game's alert manager is not called. Hidden values: a repaint settles the flash only when the readable values decide it; the events use the one value they are about, so leaving combat ends the attack flash also while current is hidden (reviewer's challenge, adopted before any code). Another slot on a button, or an emptied one, drops both. Switching the setting takes effect at once, in combat too. Not built, said in the README: a flyout that holds the spell; a ring instead of a wash (the owner's look decides). Touch point: contract action-button-signals, pinned. Review round 1 found two ways a signal could stay (a proc ending while the button's spell no longer reads; a bar switched off while its buttons signal): the glow now goes by the spell that started it, an event with a hidden spell makes every button ask the game, and a bar that leaves the painted set stops its buttons' signals; both reproduced as failing tests first. Ten tests in all failed first; mutations each fail a test (flash drop and glow drop on a slot change, the leave-combat stop, the off switch in the event handlers, the unreadable auto-repeat). Not known from the source: whether GetActionInfo's spell ID reads in combat for addon code; if not, a proc that starts in combat does not glow. That is the first thing for the owner to look at (06.6).
- 2026-12-24, slice 4: the owner's answer to 06.3 (D011): the main bar looks good; all bars get the look, and a setting chooses between it and the game's art. The owner checks the proc glow and attack flash in combat.
- 2026-12-24, slice 5: 06.4 (D011, the owner's "Build now"). One setting, "HaploBox's button look (after /reload)" (abOwnLook), off by default: on, every action, stance and pet button and the vehicle exit gets the look the main bar had as the sample; off, every button has the game's art, the main bar included. Read in the client source: the stance, pet and small templates inherit the action button template, so the art regions are the same; the small template's art update sets two sizes after the shared one; the pet's state update changes only the checked texture's strength. The choice is read once when the part starts and put on where a bar's buttons are made, so a bar made later (switched on, a profile, unlock mode's preview) wears what the others wear; a change says once in chat that it waits for /reload, and says nothing when it is changed back. No path takes the look off a live button: that would mean restoring each template's own art. The exit keeps its own icon crop. Tests first (six failed): the default on every kind and a late bar in both directions; the look on every kind; the small buttons' art replay out of and in combat (PM-1, PM-2); the pet's state update through active, attack at half strength, autocast and a change in combat (PM-1); size, scale, place, the small cooldown anchors, clicks, IDs and the stance and pet keys the same with and without the look (PM-4); the exit's checked and disabled early landing. Mutations, each failing a test: the setting read per button, the exit's crop overridden, the notice without the pending check, the art hook left off the small buttons. For the owner: with the default off the main bar shows the game's art again until the setting is ticked and the UI reloaded; the checks in combat (06.3, 06.6) are still open, and the pre-mortem's resolutions stay Pending on them.