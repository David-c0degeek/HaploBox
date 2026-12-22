# Pre-mortem records (Frames plan)

## Subject 01: one unit frame kit from the team frame (box 01.0, 2026-12-05)

Failed future: after the move, the team frame looks the same, but click-casting no longer binds some rows or the Mini Heal pet tiles (a click targets instead of casting), or a health text shows nothing in combat, and nobody notices until a dungeon, because the move changed how frames reach ClickCast and which file owns the painting.

Evidence read: Party.lua createRow 361-449, giveToClickCasters 353-359, updateHealth 526-568, updatePower 570-579, updateRange 623-637, createHeader 1096-1138, createPetTile 1163-1185; ClickCast.lua frames() 109-118 and its RowHooks.create/petCreate hooks 582-594; tests/test_clickcast.lua, tests/test_cold_load.lua.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Click-casting misses frames: a header row, a direct row or a pet tile keeps a plain target click while bindings exist. | ClickCast reads frames from AllPartyRows plus AllPetTiles and binds new ones from RowHooks.create/petCreate; moving it to the kit's button list changes which frames it sees and when. | [evidence: ClickCast.lua:109-118, 582-594] [inference] | Before merge only if a test binds every kind of frame | Test first (01.1): with a binding, every header row, direct row and pet tile carries the click keys, before and after the move; a frame made by the kit outside the team frame also gets them (the new public way). | 01.1, 01.2 | Mitigated: tests/test_unit_kit.lua binds all five header rows, all five pet tiles, a direct row and a kit button made later; a mutation back to the old frame list without the kit hook fails them and test_healer's pet-tile test |
| PM-2 | Medium | A moved painter reads a value that was file-local in Party.lua and is now a nil global; health or power stays empty. | Lua turns a missing local into a global lookup and lint ignores globals. | [evidence: program lesson origin 9a1cc52] | Before merge: behaviour tests (the secret, deficit, offline and dead paths) | Kit tests for each painting path (plain, secret, deficit, offline, dead, no unit) plus the existing team frame tests unchanged. | 01.1, 01.2 | Mitigated: kit painter tests (plain, secret, deficit, offline, dead, no unit, range) and every team frame test pass unchanged |
| PM-3 | Medium | A part that is off still reacts to new kit frames. | A new hook list on the kit is filled outside OnEnable, or the cold-load test does not count it. | [inference] | Before merge: tests/test_cold_load.lua, once it counts the kit's hook list | The kit's hook list is filled only in OnEnable; the cold-load test counts its entries by defining file like the row hooks. | 01.2 | Prevented: ClickCast fills HB.Kit.Created only in OnEnable; tests/test_cold_load.lua counts the list by defining file and its positive check sees ClickCast's entry |

Verdict: PROCEED WITH GUARDRAILS.

### Captain Hindsight calibration (2026-12-06)

| ID | Outcome | Observed impact | Detection point | Mitigation effectiveness | Severity calibration |
|---|---|---|---|---|---|
| PM-1 | Prevented Prediction | none: owner 01.3 click-casting works on rows and pet tiles | before merge (tests), confirmed in game | effective | High was right: a silent dungeon failure |
| PM-2 | Prevented Prediction | none: health and power show in and out of combat | before merge (painter tests) | effective | Medium right |
| PM-3 | Prevented Prediction | none | before merge (cold-load test) | effective | Medium right |

## Subject 06: the team frame in raids (box 06.0, 2026-12-05)

Failed future: in the first raid the healer's team frame shows the raid, but members who joined during a pull have rows that cannot be clicked (or a blocked-action message), Decursive-style dispel colours and click-casting work only on the first five, the leader lost the raid marker and ready check buttons when Blizzard's raid frames were hidden, the multibox leader no longer sees the team's gold, bags and follow state in raids, and the frame rate dips in raid combat.

Evidence read: Party.lua wanted 956-965, the party header 968-1045 (five rows made at once out of combat, 1022-1025), layoutHeader 1165-1197 (party header hides in raids, 1178), LayoutPartyFrame 1224-1315 (raids use direct rows bound to team names, 1244, 1265-1310), applyBlizzardParty 1317-1336, events 1400-1489 (0.5 s ticker over all rows 1431-1441; UNIT_AURA redraws a row's buff line 1415), HB.AllPartyRows 982-987; Dispels.lua 530 and ClickCast.lua 575 (rows they decorate); forever SecureGroupHeaders.lua 112-127, 174 (the header makes a new button when it needs one); Classic Blizzard_CompactRaidFrameManager.lua 123-213 (the manager holds raid markers, leader options, convert to raid, everyone-is-assistant); research.md 52-54, 80.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | A raid member who joins in combat gets a row that has no size, no clicks or no HaploBox look, or the game blocks an action. | The header makes a child only when it needs one (also in combat); HaploBox's row setup (size, clicks, attributes) is protected and cannot run then. The party header avoids it by making all five at once out of combat. | [evidence: SecureGroupHeaders.lua:174; Party.lua:1022-1025] | Before merge only if a test counts the rows made before combat | Make every raid header's five children out of combat when the raid layout first applies (the party header's startingIndex way); a test: 40 rows exist and are set up before combat, and a roster change in combat makes none. | 06.1, 06.2 | Mitigated: fillHeader makes all 40 raid rows out of combat (startingIndex -39); test_raid counts rows made in combat (none) and a mutation to 5 rows fails three tests |
| PM-2 | High | The multibox leader's team view (gold, bags, follow state, AWAY rows) disappears in raids, or team-only extras run on every raid member. | Today raids show the team as direct rows (Party.lua:1244, 1265-1310); a raid layout for everyone replaces that path, and row hooks assume team members. | [evidence: Party.lua:1244, 1265-1310, 573] [inference] | Silent until the owner raids | A switch "In a raid: whole raid / team only" (team only keeps today's rows unchanged); raid rows use the compact row (no stats strip, no buff line); team-only extras keyed on team names; tests for both modes. | 06.1, 06.3 | Disproven / Not Applicable by the owner: "a great example of overthinking and making up new things" on a leader/healer split; one Raid frames switch (off keeps the team rows), raid rows are tiles without team extras; tests for both |
| PM-3 | Medium | Hiding Blizzard's raid frames also hides the raid manager: no raid markers, ready check, convert to raid or everyone-is-assistant for the leader. | The manager and the raid frame container are separate frames; hiding both is the easy path. | [evidence: Blizzard_CompactRaidFrameManager.lua:123-213; research.md:54] | Silent until a raid lead | Hide only CompactRaidFrameContainer (Kit.HideBlizzard, D004 path); leave CompactRaidFrameManager; test that the manager is untouched. | 06.3 | Prevented: only CompactRaidFrameContainer is parked (Kit.ParkBlizzard); test asserts the manager stays under UIParent |
| PM-4 | Medium | Click-casting, dispel colours or indicators work on party rows but not on raid rows. | ClickCast and Dispels reach rows through HB.AllPartyRows (party header rows plus direct rows) and the kit's created hook; new raid rows outside those lists are missed. | [evidence: Party.lua:982-987; Dispels.lua:530; ClickCast.lua:575] | Before merge if a test binds all 40 rows | Raid rows come from createRow (kit button, row hooks) and are listed in HB.AllPartyRows; a test with a binding and a dispel hook on 40 stubbed members. | 06.2 | Mitigated: raid rows come from createRow and HB.AllPartyRows lists them; test binds and dispel-decorates all 40; mutation (not listed) fails |
| PM-5 | Medium | The frame rate drops in raid combat with the raid frame on. | Every shown row is redrawn twice a second (range, health, buff timers) and UNIT_AURA redraws a row's buff line; at 40 rows with frequent aura events this is work the party never had. | [evidence: Party.lua:1415, 1431-1441] [inference] | In production only (06.4) | Raid rows have no buff line; each unit event touches only its row (test counts updates); the ticker work stays per shown row; owner FPS check in 06.4. | 06.2, 06.4 | Mitigated in code (no buff line, one row per unit event, test); FPS stays with the owner check 06.4 |

Verdict: PROCEED WITH GUARDRAILS. The raid layout reuses the party header's row making and hooks; the five guardrails travel with 06.1-06.4.

### Captain Hindsight calibration (2026-12-06)

| ID | Outcome | Observed impact | Detection point | Mitigation effectiveness | Severity calibration |
|---|---|---|---|---|---|
| PM-1 | Prevented Prediction | none: owner 06.4 no blocked action, rows work | before merge (row count test) | effective | High right |
| PM-2 | False Positive / Noise | the predicted consequence happens by design and is accepted: with Raid frames on, raid rows are tiles without the team extras (gold, bags, follow state); Raid frames off keeps today's team rows. The owner chose that trade-off over a leader/healer split ("overthinking"), so the loss is a decision, not a failure | owner at design (06.1), confirmed 06.4 | n/a under the owner's decision | the risk was real but the owner rated it lower than the plan |
| PM-3 | Prevented Prediction | none: raid manager stays | before merge (test) | effective | Medium right |
| PM-4 | Prevented Prediction | none: click-casting and decurse colours on raid rows | before merge, confirmed in game | effective | Medium right |
| PM-5 | Inconclusive | no drop noticed in the owner's raid | owner 06.4 | likely effective | a full 40-player raid in combat not yet played |

## Subject 07: action bars (box 07.0, 2026-12-06)

Failed future: the owner turns the bars on; out of combat everything looks right, but in the first pull a druid's cat form shows the caster page, keys press nothing on one bar after a key was rebound, Blizzard's bar comes back over ours after combat, and a blocked-action message appears when a spell is dragged during combat. The owner switches back to Bartender4.

Evidence read: Bartender4 (ideas only, "All rights reserved" in Bartender4.toc and HideBlizzard.lua): ActionBars.lua 147-148, 270-307 (Blizzard binding names re-set as override click bindings on UPDATE_BINDINGS, out of combat), StateBar.lua 186-264 (page driver: possess/override first, then modifiers, then [bonusbar:N] stances, prowl as [bonusbar:1,stealth:1]), HideBlizzard.lua (bars reparented to a hidden frame, Edit Mode Hide avoided, Blizzard buttons unregistered with statehidden; MainActionBar keeps its events), StanceBar.lua 34-82 (Blizzard's stance button template, SHAPESHIFTBUTTON keys), PetButton.lua 56 (PetActionButtonTemplate). Forever source: ActionButton.lua 454-469, 580 (ActionBarButtonTemplate registers itself with Blizzard's action button event frames), Mainline/StanceBar.xml 3 (StanceButtonTemplate is secure, its click calls CastShapeshiftForm), ActionButtonUtil.lua 193-199 (override, vehicle, temp shapeshift and bonus bar indexes), research.md 56-64, 81.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | The main bar shows the wrong page in a form, stealth, stance, possess, override or vehicle, or after shift-scroll paging. | Paging is HaploBox's own state driver; a missing clause ([bonusbar:N], prowl, [bar:N], override/possess/vehicle) shows page 1 silently. | [evidence: Bartender4 StateBar.lua:186-264; ActionButtonUtil.lua:193-199; research.md:60] | Silent until the form is used in game | Copy the page rule of Bartender4/Blizzard: override, possess, vehicle and temp shapeshift first (page read in the secure snippet from C_ActionBar indexes), then [bar:2-6] paging, then [bonusbar:1-4] to pages 7-10 with prowl as [bonusbar:1,stealth:1]; a test per class state reads the button's resulting slot; owner check 07.3. | 07.1, 07.3 | Mitigated |
| PM-2 | High | A key presses nothing, presses a hidden Blizzard button, or stays on an old key after a rebind. | Keys are override click bindings made from Blizzard's binding names; set only once, or in combat (refused), or left behind when the part is off. | [evidence: Bartender4 ActionBars.lua:147-148, 270-307] | Before merge if a test rebinds | One owner frame per bar: on enable and UPDATE_BINDINGS (after combat when in combat) clear and set every key of ACTIONBUTTON, MULTIACTIONBAR1-7BUTTON, SHAPESHIFTBUTTON, BONUSACTIONBUTTON as SetOverrideBindingClick to our button; cleared when the part or a bar is off; tests for rebind, combat deferral and off. | 07.1, 07.2, 07.4 | Mitigated |
| PM-3 | High | Blocked-action messages or Blizzard's bars coming back over ours (after combat, Edit Mode, a vehicle). | Hiding Edit Mode systems with Hide, touching Blizzard buttons in combat, or leaving Blizzard's buttons registered so their events re-show and re-page them. | [evidence: Bartender4 HideBlizzard.lua; research.md:62] | Before production only in game (07.3, 07.5) | D004 path (Kit.HideBlizzard: out of combat, not in Edit Mode, reparent), Blizzard's buttons unregistered and statehidden, MainActionBar reparented with its events kept (as Bartender4 does); 07.3 checks our bars beside Blizzard's before any hiding. | 07.4, 07.5 | Mitigated |
| PM-4 | Medium | Errors or taint from Blizzard's ActionBarButtonTemplate on our buttons (it registers with Blizzard's event frames and assumes Blizzard's bars). | The template's OnLoad wires the button into Blizzard's action bar machinery. | [evidence: ActionButton.lua:454-469, 580] | Before production | Our buttons are SecureActionButtonTemplate with the visual ActionButtonTemplate only and our own updates (as Bartender4's button library and EllesmereUI do); stance and pet buttons use Blizzard's own StanceButtonTemplate and PetActionButtonTemplate (as Bartender4 does), which are made for that. | 07.1, 07.2 | Mitigated |
| PM-5 | Medium | Dragging or placing a spell on a bar in combat errors, or a button shows a stale icon or cooldown, or a secret cooldown value errors in combat. | Insecure PickupAction in combat; display reading values the game hides. | [evidence: research.md:64, 68] [inference] | Before merge with secret traps | Drag only out of combat (button lock, Shift to drag, as Bartender4); in combat the click casts. Display from C_ActionBar (cooldown as the game's duration objects, never compared); updates on the slot, page, cooldown, usable and range events for the affected slots; secret traps in tests. | 07.2 | Mitigated |

Verdict: PROCEED WITH GUARDRAILS. Bartender4's behaviour is the model; stance and pet buttons follow its use of Blizzard's own templates (settles research.md 81's open stance question).

### Captain Hindsight calibration (2026-12-07)

| ID | Outcome | Observed impact | Detection point | Mitigation effectiveness | Severity calibration |
|---|---|---|---|---|---|
| PM-1 | Prevented Prediction | none: owner 07.3 paging with forms and stealth, 07.5 in a dungeon and a vehicle | before merge (page tests), confirmed in game | effective | High right: silent wrong page |
| PM-2 | Prevented Prediction | none: keys press our buttons, also a left-out button's key (owner 2026-12-07) | before merge (binding tests), confirmed in game | effective | High right |
| PM-3 | Prevented Prediction | none: no blocked action; the game's bars away and back, vehicle exit works (07.5) | in game (07.3, 07.5) | effective | High right |
| PM-4 | Prevented Prediction | none: no template errors in game | in game | effective | Medium right |
| PM-5 | Inconclusive | not met in game: no spell dragged in combat | tests only | effective in tests | Medium; horizon not elapsed |


## Subject 08: bars, keys and macros between toons (box 08.0, 2026-12-06)

Failed future: the owner imports the leader's bars on a follower. Half the bar shows the wrong macros, a pet action the follower had is gone, two keys now do the wrong thing on the account set, and `/hb loadout undo` leaves the follower's bars changed. The owner goes back to Myslot.

Evidence read: Myslot (Apache-2.0, ideas only) Myslot.lua 254-326 (export kinds, base spell ids), 1360-1477 (macros matched by name and body because CreateMacro re-sorts, issue #142; created in the original pool, else the other), 2108-2364 (place only when the cursor holds something; ClearCursor after; unknown spells ignored), 2366-2407 (SetBinding per key, one SaveBindings(GetCurrentBindingSet())), 1307 (refuses in combat at the start, no check during its async run); gui.lua 774-900 (backup before import). Forever API docs: SpellDocumentation PickupSpell, SpellBookDocumentation FindBaseSpellByID / PickupSpellBookItem, MountJournalDocumentation Pickup / GetMountInfoByID, EquipmentManagerDocumentation, MacroConstants (120 account, 30 character), Keybindings.lua (account or character binding set). Codex challenges #458 (unrestorable destination actions) and #459 (binding set pinned for undo).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Slots get the wrong macro after an import that made macros. | CreateMacro re-sorts each pool by name, so an index read before the creates points at another macro; silent. | [evidence: Myslot.lua:1399-1404] | Silent until the macro is clicked | Macros made first; a slot's macro index found afresh by name and body at the moment it is placed; the test model re-sorts by name. | 08.1 | Mitigated |
| PM-2 | High | Undo leaves the toon changed: a key stays stolen, a made macro stays, a slot it emptied stays empty, or an action it cannot read back was overwritten. | SetBinding moves a key away from its old command; a slot swap or clear destroys the old action; unreadable kinds (pet actions, outfits) have no entry to restore. | [evidence: Myslot.lua:2312, 2351-2364; Codex #458] [inference] | Before merge with a round-trip test | Backup per touched slot (its old entry or empty), per touched key (its old command or none), and the macros made; a slot holding an unreadable kind is never written, not for an empty nor a replacement, and is reported; round-trip test import then undo equals before. | 08.1 | Mitigated |
| PM-3 | Medium | Combat starts during an import: blocked actions, a half-written toon nobody can tell apart. | Myslot's async import has no combat check after the start. | [evidence: Myslot.lua:1307, 91-127] | In production only | Refused in combat; macros, each bar and the keys are separate steps, combat checked before each; a stop reports what was not applied; undo works after combat. | 08.1 | Mitigated |
| PM-4 | Medium | A spell or item the receiver does not have empties the receiver's slot. | Pick up fails, the cursor is empty, and the slot is cleared or swapped anyway. | [evidence: Myslot.lua:2336-2339] [inference] | Before merge with a test | Place only when the cursor holds something after the pick-up (spell by ID, then by name); otherwise the slot is left and reported "not known here". | 08.1, 08.4 | Mitigated |
| PM-5 | Medium | Keys saved to the wrong binding set, or saved once per key. | The player can switch between account and character bindings; a save per key writes the file many times. | [evidence: Myslot.lua:2366-2407; Keybindings.lua; Codex #459] | Silent | The set is pinned at the import's start; the keys step stops if it changed; one SaveBindings to that set; undo refuses (and keeps the backup) while another set is active. | 08.1 | Mitigated |

Verdict: PROCEED WITH GUARDRAILS. Myslot's handling is the model; the combat stop and the binding-set pin go beyond it.

### Captain Hindsight calibration (2026-12-07)

| ID | Outcome | Observed impact | Detection point | Mitigation effectiveness | Severity calibration |
|---|---|---|---|---|---|
| PM-1 | Prevented Prediction | none: owner 08.4 import on another toon and team send, "loadout - works" | before merge (re-sorting macro model), confirmed in game | effective | High right: silent wrong macros |
| PM-2 | Prevented Prediction | none: owner undid a team send in game | before merge (round-trip tests), confirmed in game | effective | High right |
| PM-3 | Inconclusive | not met in game: no import has met combat yet | tests only | effective in tests | Medium; horizon not elapsed |
| PM-4 | Prevented Prediction | none: owner saw unknown spells reported, not placed | before merge, confirmed in game | effective | Medium right |
| PM-5 | Inconclusive | not met in game: no binding-set change during an import or undo | tests only | effective in tests | Medium; horizon not elapsed |

## Captain Hindsight misses

| ID | Subject | Failure | Why missed | Future lesson |
|---|---|---|---|---|
| CH-MISS-1 | 02 | Switching a part on or off on the hunter kept asking for a reload after every reload: the switch went into the profile chosen a few seconds after login (role, leader, window size), and every login started from the first profile again. Fixed in 04632f4 (parts on or off belong to the toon). | No pre-mortem for 02; part switches were tested per profile, never across the login-time profile switch. | Any setting that needs a reload must live where the next login reads it first; test it across the automatic profile switch after login. |
| CH-MISS-2 | 07 | Keys and clicks on the new action buttons pressed visibly and cast nothing: with "SecureActionButtonTemplate, ActionButtonTemplate" the flyout template's OnClick (only opens a popup) replaced the secure click. Fixed in 49ca53d (secure template last). | PM-4 looked at the template's OnLoad wiring, not at which template's OnClick wins in a template list. | Before relying on a template's script, read every template it inherits and the order a template list applies them in (lessons.md 2026-12-06). |
| CH-MISS-3 | 07 | A helpful spell with no target went to the nearest friendly NPC: the game's Auto Self Cast does not reach addon action buttons. Fixed in 558944d (self-cast written out in the click wrap). | The prediction set assumed the game's casting options apply to secure action buttons as to its own. | Check every game cast option (self, focus, mouseover cast) on an addon button in game before the owner check (lessons.md 2026-12-06). |
