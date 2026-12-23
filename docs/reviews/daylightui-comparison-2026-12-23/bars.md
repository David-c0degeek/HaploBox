> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Action bars: DaylightUI (THEIRS) vs HaploBox (OURS)

Read-only study, 2026-12-23. THEIRS = D:/repos/DaylightUI v3.0.4 (all rights reserved: nothing below is copied, only described; identifiers and file:line are citations). OURS = the HaploBox tree. Paths under THEIRS are relative to DaylightUI_ActionBars/ unless they start with "core:" (repo root) or "tests/". Game source = D:/repos/HaploBox-refs/clones/wow-ui-source-forever ("game:").

Read in full: THEIRS Buttons.lua, Bars.lua (1-350, 516-751), Paging.lua, Park.lua, Hide.lua, Keys.lua, Small.lua, Module.lua, toc, Defaults.lua 1-200, tests/test_ab_speed.lua, core PadInvite.lua; OURS ActionBars.lua. Read by header comment plus function list only (design described from those, details UNVERIFIED where marked): Skin.lua, Cooldowns.lua, Menus.lua, Totems.lua, TotemSets.lua, Ping.lua, RankUp.lua, Diag.lua, BuffBars.lua, Shape.lua, Options.lua (790-852 read), all Cdm*.lua, Pad*.lua, core Pad.lua, core Fade.lua.

Size: THEIRS 30,459 lines in 40 files for this module (about 17,000 of them the Cooldown Manager, about 2,400 the controller bars) plus core Pad.lua 2,103. OURS ActionBars.lua 829 lines.

## 1. Inventory (THEIRS)

| Feature | Where |
|---|---|
| Eight action bars of 12 own buttons, plus stance, pet, possess and totem bars, declared as one table of bar definitions with a "kind" each | Bars.lua:20-45 |
| Own secure action buttons from the game's full action-bar button template plus the secure action template last | Buttons.lua:102-156 |
| Per-bar shape: button count, rows, size %, height %, spacing, vertical, start corner | Bars.lua:83-157, Shape.lua, Defaults.lua:20-44, Options.lua:790-847 |
| Per-bar visibility (always / combat / out of combat / hidden) as a state-driver tail, prefixed by the kind's own hide clauses | Bars.lua:48, 160-170; Buttons.lua:189-192; Small.lua:37-82 |
| Bar 1 paging: override, vehicle, possess, temp shapeshift, held modifier / target pages, manual pages, forms | Paging.lua:142-161, 202-210 |
| Form-based paging for druid, rogue stealth, priest Shadowform instead of bonus bar | Paging.lua:35-86, 120-138 |
| Optional prowl page (off by default); "keep own buttons in forms" (autoPage off) | Paging.lua:42-48, 167-172 |
| Bars 2-8 paging per stance, form, modifier, friendly / enemy target | Paging.lua:375-450 |
| Powershift hold: three named secure buttons a druid macro clicks so bar 1 shows the form's page during the caster-form gap | Paging.lua:255-306 |
| Key bindings are left on the client's own action commands, which fire the client's concealed buttons (the code calls them twins). The addon's buttons carry no binding: they display the key label and mimic the pushed state | Keys.lua:1-5, 24-41, 158-175 |
| Flyout slots: override binding clicks the own button; flyout direction per bar position; flyout tray strata fix | Keys.lua:110-154 |
| Quick Keybind mode on own buttons; second key per button through an own key-capture frame and a two-chip strip; /kb | Keys.lua:397-615 |
| Spell-name to key map (also through macro text) for Cooldown Manager icons, gamepad variant | Keys.lua:177-362 |
| Painters for icon, count, macro name, cost, checked, auto-attack flash, usable, equipped, cooldown (three sweeps), proc, range | Buttons.lua:359-459 |
| Range: event per slot plus a 0.2 s poll only while a target exists | Buttons.lua:504-535, 690-694 |
| Usable / range / out-of-power look, proc border, press dip, shapes, per-bar look overrides, short key text, spell cost text, cooldown number options | Skin.lua (1,759 lines; header 1-16; settings Defaults.lua:139-194) |
| Ready ping: icon pops once when a real (non-GCD) cooldown ends | Ping.lua:1-10 |
| New rank replaces the previous rank on the bars; talent-set memory | RankUp.lua:1-11 |
| Game bars put away under a hidden frame; twins moved out of their bars | Park.lua:22-107 |
| Leave-vehicle button kept, moved beside bar 1, with its own unlock handle | Park.lua:109-176 |
| Bag bar and micro menu: hide (park), show, fade, move, size through Edit Mode's stored setting | Hide.lua |
| Micro menu and bag bar re-skin with own icons | Menus.lua:1-11 |
| Fade per bar, bag bar, micro menu, controller bars, totem timers, through the core fade engine | Bars.lua:204-275, core:Fade.lua:1-25 |
| Shared background panel for touching bars | Bars.lua:286-350 |
| Totem bar holder, totem timers on the player frame, all totem sets as rows | Totems.lua, TotemSets.lua:1-14 |
| Extra Abilities button moved off the bars through the Edit Mode layout | Bars.lua:520-538 |
| Cooldown Manager: skin of the game's viewers, own free layout of pieces and groups, own icons for spells the game does not display, aura holders on the client's aura container, cooldown and aura bars, per-spell effects, reactive-strike window timer, on-screen editor, import of the game's export string and of own layouts, switching hidden buffs on in the game's saved layout, tour | Cooldowns.lua, BuffBars.lua, CdmData/Rows/Own/Auras/Bars/Effects/Window/Editor/Card/Import/Switch/Guide/Custom/Tether/Spells.lua (headers) |
| Gamepad: skin of the game's controller bars; own "picture" bars over see-through game buttons; mouse clicks on them through unseen secure buttons; HUD and wheels; core window navigation; role-invite popup | PadSkin.lua, PadBars.lua, PadClicks.lua, PadHud.lua, PadWheel.lua (headers), core:Pad.lua:1-56, core:PadInvite.lua |
| Diagnostics: /dui bars prints bar 1's page against the page the game would pick | Diag.lua:1-3 |
| Third-party hook-in: tells ManaRise about the buttons | Bars.lua:736-748 |

## 2. How THEIRS does it

### Button creation
- Own buttons, not the game's reused. Template pair: the game's full action-bar button template (with the game's mixin, event list registration, Quick Keybind, flyout) and the plain secure action template last, so the secure click handler wins (Buttons.lua:98-106). The game's stance, pet and possess buttons are reused and only reparented (Small.lua:14-27).
- Because the full template registers each button in the game's shared event list and per-action watchers, they then undo that: the last entry of the events frame's list is set to nil in place (Buttons.lua:62-75), the button is taken out of the action and update watcher tables and its dirty flags cleared (Buttons.lua:77-90), the range/usable watcher methods and two attribute-writing methods are replaced by no-ops (Buttons.lua:92-129), and the template's Update method is replaced by a queue request (Buttons.lua:130-133). Leftover state from the template's first update for slot 1 is reset by hand (icon tint, autocast corners; Buttons.lua:109-122).
- The button's slot is its "action" attribute; ID is 0 (Buttons.lua:134-136). Paging rewrites that attribute per button through a child-update snippet (Paging.lua:249-251).
- Clicks: AnyUp only, key-down off on the own button (Buttons.lua:137-138). Keys never click the own button (except flyout slots), so key-down casting stays the game's.

### Keys
- No override bindings for normal slots. The key presses the game's hidden button; the own button mirrors the press through post-hooks on the game's four key handler functions (Keys.lua:158-175) and a 0.1 s poll that only runs while a key is down, to clear a missed key-up (Keys.lua:54-98).
- The price: the hidden button must cast the same slot the own button shows. The page is written onto each hidden button's own page attribute from the secure state snippet, only when it differs (Paging.lua:216-246), with frame refs set up out of combat (Paging.lua:309-314).

### Taint avoidance (the bulk of the design)
- Game bars are reparented under a hidden frame, never shown or hidden by addon code (Park.lua:1-8, 32-35). Bars 2-8 lose all events; the game's per-action events frame loses all events (Park.lua:82-98).
- The twins are taken off the game's button event list and moved out of their bars onto the hidden frame, so the game's bars hold nothing protected and the game's show/hide pass over them cannot be blocked (Park.lua:43-78).
- Nothing is written on game-owned buttons from insecure code; "statehidden" is only set on own buttons (Bars.lua:137-151).
- No SetPoint hook on the leave-vehicle button or micro menu; instead a re-place one frame after the events that move them (Park.lua:109-117, Hide.lua:111-117). Post-hooks are limited to global functions (UpdateMicroButtons, two micro-menu full-screen functions; Hide.lua:208-220) and the Edit Mode manager's OnHide.
- A repo-wide guard test forbids method hooks and SetScript on game frames unless listed with a reason (tests/test_guards.lua:248, 266; tests/guards_allow.lua).
- Range checks: they never call the client's range-check switch; a test counts zero calls (Buttons.lua:451-458; tests/test_actionbars.lua:2621-2640). See section 7.

### Secret values
- Rule stated at Buttons.lua:197-201: values that can be secret (count, cooldown times) are handed whole to widgets, never compared.
- Cooldown: plain start/duration go to the normal cooldown setter; secret ones go through the duration object, fetched only then because each fetch allocates (Buttons.lua:241-255). Loss-of-control and charge sweeps are skipped when a plain count says none apply, and slots learned to have no charges are remembered (Buttons.lua:257-277, 410-435).
- Count compare is skipped when secret (Buttons.lua:370-378, 586-591).
- Usable, range, current, auto-repeat, texture are treated as plain and compared directly (Buttons.lua:382-396, 456-458). UNVERIFIED whether these can ever be secret on this client; OURS guards them (ActionBars.lua:246-258). A failing painter is caught by one protected call per button and the remaining painters resume (Buttons.lua:461-498).
- Key map: a secret slot makes the map "partial"; it is cached until combat, restriction state, bars or bindings change (Keys.lua:268-286, 344-362).

### Combat lockdown
- Everything secure is built while the files load, before lockdown returns, so a reload in combat builds the same way (Bars.lua:6-8, 677-734, 750).
- Layout, paging rules, parking, flyout bindings and directions all go through one keyed after-combat queue (DUI.AfterCombat(fn, key); Bars.lua:568-582, Keys.lua:634-642, Park.lua:103, Paging.lua:330-345).
- Paging and visibility are state drivers with secure snippets; rules are only re-registered when the rule string changed (Paging.lua:351-359, 438-450).

### Idle cost and throttling
- One event frame for all buttons; an event maps to a set of painter names, "all", or a function (Buttons.lua:640-713).
- Painter requests are merged and run once on the next frame (Buttons.lua:566-627). Hidden buttons are skipped and marked stale, then painted in full on show (Buttons.lua:143-148, 603-620).
- "Unchanged" checks for usable, range and count skip the paint (Buttons.lua:577-601).
- Slot-to-buttons index built lazily and dropped when any button's slot changes (Buttons.lua:26-44).
- ACTION_USABLE_CHANGED paints from the event payload, not a fresh query (Buttons.lua:671-687).
- UPDATE_SHAPESHIFT_FORM repaints only when a form/bonus-bar state string changed (Paging.lua:88-118; Buttons.lua:698-703).
- OnUpdate handlers exist only while needed: flash while something blinks (Buttons.lua:289-296), range poll while a target exists (Buttons.lua:525-535), key poll while a key is down (Keys.lua:58-65).
- Flyout binding rebuild is coalesced to one per frame (Keys.lua:389-392).

### Settings, defaults, options
- One nested defaults table per module (Defaults.lua:46-198); bars under bars.<key>, look under look, per-bar look overrides in barLooks.
- Options are data: cards of items { type, key (dotted path), label, desc, min/max, disabled(get), hidden() } built per bar definition and per kind capability (Options.lua:790-847). The window, search and controller navigation are generic.
- Module registration lists the parts its files define so a missing file disables the module with a message (Module.lua:5-23).

## 3. OURS (HaploBox)

| Aspect | OURS | Difference |
|---|---|---|
| Buttons | Own buttons from the game's base visual action template plus the secure template last (ActionBars.lua:49-51, 537-575). Stance and pet buttons are new buttons from the game's stance/pet templates (469-484) | The base template has no action-bar mixin, so it never enters the game's event list (game: Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml:4 vs :189; registration only in ActionBarActionButtonMixin:OnLoad, Shared/ActionButton.lua:454-469). OURS needs none of THEIRS' un-registering. Quick Keybind is added by mixing in the game's mixin (430-443) |
| Slot | Fixed bars: "action" attribute. Main bar: button ID 1-12 plus the header's page via useparent (552-560) | THEIRS writes "action" per button on each page change; OURS lets the game compute it. Simpler |
| Keys | Override click bindings onto own buttons, rebuilt out of combat on every binding change (340-352, 370-379); buttons take AnyUp and AnyDown (561) | THEIRS keeps keys on the game's hidden buttons. OURS has no twin page sync to maintain, but needs the pet-battle hand-back (357-367) and cannot rebind in combat |
| Paging | State driver with named states for vehicle/override/temp, pages read inside the snippet from the game's own index functions (147-161); druid by form (134-145); rebuild on forms change (707-715) | THEIRS reads the indexes insecurely with fallbacks 33/31/32 (Paging.lua:16, 143-146); OURS reads them in the secure snippet, which is the more exact way. THEIRS also handles rogue and priest by form, held-modifier and target pages, bars 2-8 paging, powershift hold |
| Painting | Per-event part painters on every indexed button, immediately (326-331, 761-776); slot index rebuilt eagerly (304-316) | No coalescing, no hidden-button skip, no unchanged skip |
| Cooldown | Always the duration object, two pcalls per button per event (203-210) | THEIRS uses plain numbers when plain and only then allocates; also charge and loss-of-control sweeps, which OURS lacks |
| Range | Calls the client's range-check switch with true for every indexed slot on each index rebuild, never false (312); repaints on the range event (764) | THEIRS forbids this call (section 7). No poll in OURS |
| Usable / checked | Guarded against secrets; tint stays when secret (246-258) | Safer than THEIRS |
| Self cast | Own secure pre-click snippet for Auto Self Cast, focus cast, mouseover cast (171-188, 384-395, 574) | THEIRS has none in the files read (UNVERIFIED for Skin.lua) |
| Game bars | Kit.ParkBlizzard per bar with an "on" predicate and a moved callback; buttons stay inside their bars (666-675) | THEIRS additionally strips events and moves twins out of the bars, because its keys still press them. OURS' parked bars keep their events |
| Vehicle exit | Own plain button with taxi early landing (486-519, 287-293) | THEIRS moves the game's button and fights Edit Mode re-anchoring (Park.lua:109-200) |
| Micro menu | Only kept on screen when the game lays it onto a parked vehicle bar (650-661, 824-827) | THEIRS: full hide/show/fade/move/size/skin |
| Layout | Buttons, per row, size from fixed choices as cycle options (62-90, 607-626) | THEIRS: sliders, height, spacing, vertical, corner |
| Visibility | Fixed per kind (49-59, 638-645) | THEIRS: user choice per bar plus fade |
| Options | Flat keys generated per bar into one item list (73-98) | THEIRS: nested table plus cards |
| Missing in OURS | Proc glow, auto-attack flash, equipped border, charge/loss-of-control sweeps, cost text, ready ping, rank-up, possess and totem bars, second key, fade, per-bar paging, Cooldown Manager work, gamepad | grep of ActionBars.lua for glow/flash/charges/LossOfControl/IsEquipped returned only the keybind highlight (432) and the charges count event (770-776) |
| Other OURS files | SpellMacros.lua (macros from the spellbook), Cast.lua (assist-or-cast secure buttons for the team), Loadout.lua (bars, bindings, macros between toons with undo), ClickBind.lua (click-cast binding from the spellbook), Bindings.xml (team bindings incl. three CLICK bindings) | THEIRS has no equivalent of any of these in this area |

## 4. Verdict table

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Button creation | ours better | Base template never joins the game's event list; THEIRS needs Unlist/Unwatch/no-op methods and state resets to undo the full template (Buttons.lua:62-133) and had bugs from it (CHANGELOG.md:1934, 2138, 3047, 3082) |
| Key handling | equal, different trade | THEIRS: native key-down, hold-to-cast, vehicle keys, no rebind in combat, but twin page sync and five rounds of "blocked" fixes (CHANGELOG.md:1483, 1565, 1656, 1724, 1762, 1790). OURS: 40 lines (ActionBars.lua:340-379), plus pet-battle hand-back |
| Main bar paging core | ours better (small) | Special pages read inside the secure snippet (ActionBars.lua:156-161) vs insecure read with fallbacks (Paging.lua:16, 143-146) |
| Form paging coverage | theirs better | Rogue stealth and priest Shadowform by form, stale bonus bar documented (Paging.lua:25-57; CHANGELOG.md:590, 1565-1566, 1726, 1757). OURS: druid only (ActionBars.lua:134-145) |
| Powershift page hold | missing in ours | Paging.lua:255-306 |
| Held-modifier / target pages, bars 2-8 paging | missing in ours | Paging.lua:174-200, 375-450. Owner has not asked for it |
| Paint throttling | theirs better | Next-frame merge, hidden skip, unchanged skip (Buttons.lua:566-627); OURS paints every button per event (ActionBars.lua:326-331) |
| Cooldown draw | theirs better | Plain path avoids a new object per button per event; charges and loss of control drawn (Buttons.lua:241-255, 410-435). OURS: ActionBars.lua:203-210 |
| Range | theirs better | Event plus a target-only poll, and no call to the client's range switch (Buttons.lua:451-458, 504-535). OURS calls the switch unbalanced (ActionBars.lua:312) |
| Secret safety of usable/checked | ours better | Explicit guards (ActionBars.lua:246-258) vs direct compares (Buttons.lua:382-396) |
| Proc glow, attack flash, equipped border | missing in ours | Buttons.lua:386-389, 398-404, 437-450 |
| Auto self cast / mouseover cast on own buttons | missing in theirs (UNVERIFIED for Skin.lua) | ActionBars.lua:163-188 |
| Stance / pet bars | equal | THEIRS adopts the game's buttons (Small.lua); OURS builds from the game's templates and paints (ActionBars.lua:219-235, 469-484). Both work without writing on game buttons |
| Vehicle exit | ours better | One plain button (ActionBars.lua:486-519) vs re-anchor fights (Park.lua:109-200; CHANGELOG.md:2233, 3122) |
| Pet battle keys | missing in theirs as code (not needed: keys never leave the game's buttons) | ActionBars.lua:354-379 |
| Bar shape options | theirs better | Bars.lua:83-157 vs ActionBars.lua:607-626 |
| Visibility choice and fade | missing in ours | Bars.lua:48, 204-275 |
| Micro menu / bag bar control | theirs better | Hide.lua, Menus.lua; OURS only parks (Minimap.lua:199, Bags.lua:1122) |
| Second key per button | missing in ours | Keys.lua:421-458 |
| Rank-up on bars | missing in ours | RankUp.lua:1-11 |
| Cooldown Manager layout, import | missing in ours | Cdm*.lua |
| Gamepad | missing in ours | Pad*.lua. No owner need known |
| Bars/bindings/macros transfer between toons | missing in theirs | Loadout.lua:1-7 |
| Team assist / heal-tank secure buttons | missing in theirs | Cast.lua:1-40 |
| Diagnostics command for paging | missing in ours | Diag.lua:1-3 |
| Tests | theirs better in volume, ours adequate | Section 8 |

## 5. Ideas worth adopting (value against effort)

1. **Stop calling the client's range-check switch; poll instead.** Remove the call at ActionBars.lua:312. Keep the range event handler; add a 0.2 s poll that runs only while a target exists and only repaints a button whose answer changed. Lands in ActionBars.lua. Removes one line, adds about 20. Reason: THEIRS shipped a full client crash from extra calls to this switch (section 7). OURS calls enable repeatedly and never disable. Whether that exact pattern crashes is UNVERIFIED, but the downside is a client crash that survives reload. Highest value, low effort.
2. **Merge painter requests to the next frame and skip hidden buttons.** A set of part names collected per frame, one pass over shown buttons, a stale flag painted on show. Lands in ActionBars.lua around paintPart (326-331) and the event table (761-776). Adds about 30 lines, removes none. Helps Roundoff 01.10/01.11 if the cpu report names these handlers; do it only if measured, per KISS.
3. **Cooldown from plain numbers when plain; duration object only when secret.** Avoids a new object and two pcalls per button per cooldown event. Lands in paintCooldown (ActionBars.lua:203-210). Neutral in size.
4. **Rogue stealth by form.** One more entry in the form table and the class check (ActionBars.lua:134-150). THEIRS found the bonus bar stale for rogues too (CHANGELOG.md:590). About 5 lines. OURS has a test "a rogue in stealth: page 7" (tests/test_action_bars.lua:192) that the harness passes, so this is a live-game question first.
5. **Powershift hold button.** Only if 01.9 comes back failing in game: a named secure button the shift macro clicks that arms the main bar with the form's page until any form is reported. Lands in ActionBars.lua, about 40 lines plus a macro line the owner must add. Heavier than we need unless the owner still sees the caster bar.
6. **Paint ACTION_USABLE_CHANGED from its payload.** OURS re-queries inside the event (ActionBars.lua:771-775); THEIRS saw a stale answer there (Buttons.lua:671-687). About 5 lines changed in paintTint's caller.
7. **Repaint on form events only when the form state changed.** OURS repaints all on every UPDATE_SHAPESHIFT_FORM (ActionBars.lua:777-779); paladin auras and hunter aspects fire it often (CHANGELOG.md:589). A cached state string compare, about 10 lines.
8. **Proc glow and auto-attack flash.** Two small painters on the game's own alert manager and the template's flash texture. About 30 lines. Product decision for the owner; fits styling-list B10.
9. **A paging diagnostics line** (/hb command printing main-bar page against the game's own) would make 01.9 and 06.2 checks one-step. About 20 lines, removable after the checks.

Heavier than we need (do not adopt): the twin-button key path (Park.lua twins, Paging.lua:216-246) since override clicks already work; the full template with un-registering; per-bar look system and shapes (Skin.lua); background panel merging; second-key capture strip; the Cooldown Manager layout stack (17k lines); gamepad bars; Edit Mode layout rewriting for the extra button, totem bar and leave button.

## 6. What HaploBox does better or has that they lack (keep)

- Base visual template, so no game event-list cleanup (ActionBars.lua:49-51).
- Main bar slot computed by the game from ID plus header page (552-560); special pages read in the secure snippet (156-161).
- Secret guards on usable, range, checked, stance state (225-228, 246-258).
- Auto Self Cast, focus cast and mouseover cast on own buttons (163-188).
- Own vehicle exit with early landing (486-519).
- Every Blizzard touch point tagged with a contract id (for example 50, 102, 113, 429, 579, 649).
- Loadout.lua, Cast.lua, SpellMacros.lua, ClickBind.lua: no counterpart in THEIRS.
- One file of 829 lines against about 11,000 for the same core (bars, buttons, keys, paging, skin, hide, park).

## 7. Their known problems (do not inherit)

- **Client crash from the range-check switch.** Calling it from addon code unbalanced a client-side count that survives reload; the next enable by the game asserted (Buttons.lua:451-455; tests/test_actionbars.lua:2621-2625; CHANGELOG.md:2839). Game side: the switch is called in matched pairs by the range-check frame only (game: Shared/ActionButton.lua:395-412). Their follow-up: buttons no longer lit up in range until a poll was added (CHANGELOG.md:2828).
- **Blocked actions from tainted game bars**, fixed over many releases: stance buttons at combat start (CHANGELOG.md:1483), MultiBar messages (1565, 1724), SetShown after looting (1762, 1790), dungeon floods (1656). Root causes per their comments: attributes written on game buttons keep taint (Park.lua:6-8; Bars.lua:145-149); protected twins inside unprotected game bars (Park.lua:58-64). OURS parks bars with their buttons inside and writes nothing on them; the same class of error is still possible if anything of ours taints the game's bar pass. Covered by Roundoff 06.4.
- **Template leftovers**: every button gray after login (2138), all flashing after a reload in combat (3047), yellow autocast corners (1934), secret cooldown error on hover (3082). All from using the full template. OURS avoids by template choice.
- **Stale bonus bar**: druid (1844), rogue (590), priest forms (1566, 1726, 1757).
- **Redraw storms** on form events for aura/aspect classes (589) and on target change (2924).
- **Hooks on game frames break protected calls**: no SetPoint hook on Edit Mode-managed frames (Park.lua:113-115); CONTRIBUTING.md:60-62.
- **Third-party restyle taint on controller buttons** (CHANGELOG.md:259, 506).
- **Talent-set swaps and rank-up** filling the wrong slots (407, 426).
- **Totem bar in fights** (1163).

## 8. Their tests

Lua test suite against a stub of the game (tests/stub.lua), no client needed (CONTRIBUTING.md:25-37).

- tests/test_ab_speed.lua (254 lines, 8 tests): counts work, not time. Usable change reads no cooldown for spells known ready, re-reads once after combat starts (48-92); spell list read once per fight unless an answer was secret (96-126); no re-layout when pieces are unchanged (129-149); pet events handled once per frame (152-170); one cooldown query per spell per paint across buttons (183-204); partial key map cached until bars, bindings or combat change (208-235); totem time key changes exactly when its text does (238-254).
- tests/test_actionbars.lua (3,611 lines, about 170 tests): older engine and skin; includes zero calls to the range switch (2621), slot lookup without asking every button (2592), usable from payload (2775), hidden buttons catch up on show (2851), blink and key poll only while needed (2939), failing painter reported and the rest run (2989).
- tests/test_bars.lua (3,246 lines, 176 tests): own bars against a fake secure mode. Not read in detail (UNVERIFIED content beyond its header).
- tests/test_guards.lua (12 tests): source scan for patterns that broke the game; allow-list with reasons in tests/guards_allow.lua.
- Others by header: test_options_bars, test_fade (97), test_totem_sets (12), test_padbars (56), test_pad (76), test_pad_invite, test_cdm* (seven files), test_panel_taint (12).

OURS: tests/test_action_bars.lua, 922 lines, 50 tests, behaviour-level, including part-only paints (849-898) and secrets passed on untested (327).

Worth copying as a technique: a test that counts calls to a dangerous or costly game function and asserts zero or one.

## 9. Roundoff boxes touched

| Box | Relation | Could their approach close it |
|---|---|---|
| 01.9 (bear page after the bear macro, never confirmed) | Same fault THEIRS documents as stale bonus bar plus the caster-form gap (Paging.lua:25-33, 255-263) | Paging by form is already in OURS. If the owner still sees the caster bar briefly, the hold-button technique closes it; otherwise the box closes by the owner's check alone |
| 01.10 / 01.11 (cpu in a busy city) | Action bar events are a likely cost source | Ideas 2, 3, 7 are ready if the report names these handlers |
| 06.2 (a vehicle's bar) | OURS vehicle page and exit unverified in game | THEIRS confirms pages exist for override/vehicle/temp on this client (Paging.lua:14-16, values 33/31/32 "confirmed in game" by their comment; UNVERIFIED by us). A diagnostics line (idea 9) shortens the check |
| 06.4 (dungeon with every part on, no blocked action) | Section 7's blocked-action history is the risk list | Not closed by code; gives the owner what to watch: stance swap in combat, looting in combat, page change in combat |
| 08.2 / 08.3 with styling-list B10 (action buttons keep the game's art) and B14 | THEIRS hides game art by alpha and draws a border shell (Skin.lua:1-16) | Technique only; scope is the owner's mark in styling-list.md |
| 07.x | Abandoned (D005); their look options do not reopen it | No |
