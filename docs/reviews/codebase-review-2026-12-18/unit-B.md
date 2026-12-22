# Unit B: addon frames, bars and combat

Review of the frozen copy at commit 9eac7ef. File and line references are relative to the repository root and use the line numbers of that copy.

## 1. Scope and method

**Files read in full (22, 10,390 lines):** UnitKit.lua, Party.lua, UnitFrames.lua, CastBars.lua, ActionBars.lua, Auras.lua, Buffs.lua, Indicators.lua, Heals.lua, Dispels.lua, ClickCast.lua, ClickBind.lua, Cast.lua, Lead.lua, SpellMacros.lua, SpellbookPages.lua, Meters.lua, Hazards.lua, HazardData.lua, Pets.lua, Death.lua, Loadout.lua.

**Read in part (support for the claims below):** Core.lua (message policy and sender checks, event dispatch, HB.Norm, HB.UnitIdent, HB.AfterCombat, HB.FromGroup, HB.MyClass), Style.lua (ClassColor), docs/code-rules.md, docs/compliance.md, docs/code-review-2026-12-04.md, docs/roadmap.md (decisions P015, P021-P023, P027; backlog R011, R017), README.md (the sections for this unit), tests/blizzard/contracts.json (party-raid-park, unit-frames-hide, cast-bars-hide), tests/run.py, tests/helpers.lua.

**Sampled (grep and partial reads, not read in full):** the 27 test files of this unit (9,621 lines, 561 tests): test_loadout, test_lead, test_header, test_heals, test_indicators, test_action_bars, test_cast, test_dispels were opened where a candidate finding needed a coverage check; the others were only searched.

**Host behaviour** was taken only from the game UI source for this client (D:/repos/HaploBox-refs/clones/wow-ui-source-forever): the generated API documentation (secret flags, signatures) and Blizzard's own call sites. Nothing was run in the game, so every statement about what the client does at run time is an inference from that source.

**Commands run (all read-only on the copy):**

| Command | Result |
|---|---|
| `wc -l` on the scope files | 10,390 lines |
| `grep -rn Coalesce` over the copy | no hit (the standard's S-10 source names `HB.Coalesce`; no such helper exists) |
| `grep` of the API documentation for the secret flags of UnitName, UnitIsGroupLeader, UnitInRange, UnitHealth, UnitGetIncomingHeals, GetComboPoints, UnitPowerMax, GetRaidTargetIndex, UnitThreatSituation, GetAuraDataByIndex and others | flags as quoted in the findings |
| `grep`/`sed` of Blizzard call sites: GetActionInfo (Blizzard_ActionBar/Shared/ActionButton.lua), UnitGetIncomingHeals (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1186), PromoteToLeader, PartyFrameMixin:UpdatePartyFrames, the macro name edit box (Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml:1845) | as quoted in the findings |
| Script: every `HB.*` export of the scope files checked for a reader in another TOC file or Bindings.xml | five without one: HB.CastCommand, HB.PrintRoleControls, HB.ToggleSpellMacros, HB.TeamDeathAction, HB.ToggleLoadout, all recorded macro entry points (roadmap P027) |
| `python run_b.py <copy> repro_b.lua` (scratchpad/B; the loader of tests/run.py: stubs.lua, the TOC files, helpers.lua, lupa lua51) | five scratch cases; output quoted in B-F1, B-F5, B-F6, B-F7, B-F8 |
| `python run_b.py <copy> repro_b2.lua` | `Party.lua:184: attempt to index local 'name' (a nil value)` (B-F8) |

The project's own suite and luacheck were not run (out of this unit's brief). Scratch files: <scratch>/B/run_b.py, repro_b.lua, repro_b2.lua.

## 2. Architecture notes

- **Kit and consumers.** UnitKit.lua holds the shared parts (bars, secret-safe painters, portrait, secure unit button, aura rows in the game's aura containers, hiding and parking of game frames, range fade, cast reading). Party.lua (team and raid rows on a secure group header), UnitFrames.lua, CastBars.lua, Buffs.lua and Dispels.lua build on it. Row add-ons (Auras, Indicators, Pets, Dispels row edge) attach through `HB.RowHooks` instead of editing Party.lua.
- **Combat lockdown.** Every protected change found (header attributes, secure button attributes, state drivers, hiding or parking of game frames, bindings) is behind `InCombatLockdown()` with `HB.AfterCombat` or a pending flag. No unguarded protected call was found in this unit.
- **Secrets.** Health, power, cast timing, meter values and aura data go to status bars, `SetFormattedText`, the game's timer and aura containers. Meters.lua is the cleanest example (`orDefault`, `plainNumber`, `put`). The exceptions are listed in B-F11.
- **Remote actions.** Death (kind D) and Cast act only on the stored leader's message or the player's own press; Lead (kind H) accepts a handover from a team member in the group with the same roster hash and a newer epoch. All three have rows in docs/compliance.md. Loadout send (kind L) has none (B-F4).
- **Hostile team member surface (Loadout).** A sender must pass `HB.FromTeamHere` on receipt and again on Accept (Loadout.lua:809, 779), the channel is whisper only, replays are dropped by id, the assembler is bounded, and `Loadout.Decode` enforces a schema with length and count limits. What passes the schema is still powerful: macro bodies up to 255 bytes with any content and up to 1000 key bindings to any command name of 64 bytes or less. The consent popup is the only gate.
- **Hooks.** All hooks on game objects in this unit are post-hooks (`hooksecurefunc`, `HookScript`) with `blizzard:` tags.

## 3. Capability traceability

| Capability (README) | Classification | Status | Wired-usage evidence |
|---|---|---|---|
| Team frame rows on the secure group header; raid frames (README:25-104) | documented-current | Implemented; "not yet checked in the game" for raid | Party.lua:1115-1117 (header child binding), 1651-1652 (layout on roster events), 1675 (events) |
| Mini Heal and simple views (README:65-67) | documented-current | Implemented | Party.lua view selection via HB.AppliedView, read by Pets.lua:140 |
| Incoming heals: the game's numbers where it reports them; team announcements "on clients without them (WoW Forever)" (README:57, 323) | documented-current | Partial / Doc Drift: on this client the announcement path is never displayed (B-F2) | Indicators.lua:35-39; Heals.lua:1-2 |
| Decurse row edge and decurse bar (README:106-110) | documented-current | Implemented | Dispels.lua:583-597 (events), header-based bar |
| Meters: three windows, threat, aggro warning, docking (README:126-128) | documented-current | Implemented | Meters.lua:804-848 (events), 146-195 (paint), 555-579 (aggro) |
| Unit frames with auras and class resources (README:130-140) | documented-current | Implemented | UnitFrames.lua:512-536 (apply), 591-635 (events) |
| Cast bars (README:142-144) | documented-current | Implemented; "not yet checked in the game" | CastBars.lua; UnitKit cast reading |
| Action bars, paging, stance and pet bars, quick keybind (README:146-148) | documented-current | Implemented; "not yet checked in the game"; repaint cost B-F3 | ActionBars.lua:709-720 |
| Your buffs and debuffs (README:176-178) | documented-current | Implemented | Buffs.lua on K.AuraRow |
| Click-casting, binding from the spellbook (README:184-196) | documented-current | Implemented | ClickCast.lua (attributes written out of combat), ClickBind.lua |
| Team death controls (README:48, 284) | documented-current | Implemented | Death.lua, kind D with leader policy in Core.lua |
| Taking over as leader; follow and assist keys (README:514-516) | documented-current | Implemented; "not yet checked in the game"; B-F7 | Lead.lua:88-100, 193-216, 225-232 |
| Assist-or-cast buttons (README:305, 520) | documented-current | Implemented; "do not rely on them yet" | Cast.lua:322-330 |
| Spell macros from the spellbook (README:318, 522) | documented-current | Implemented | SpellMacros.lua:91-152, 302-307; SpellbookPages.lua:93-169 |
| Hazard warnings (README:36, 316) | documented-current | Implemented | Hazards.lua:139-166, 262-278; HazardData.lua |
| Pets (README:315) | documented-current | Implemented | Pets.lua:227-242 |
| Bars, keys and macros between toons, off by default (README:324, 419) | documented-current | Implemented with defects B-F1, B-F5, B-F6; send not in compliance.md (B-F4) | Loadout.lua:82-96, 396-404, 477-533, 779-809, 891-896 |

## 4. Findings register

### B-F1 · Medium · Incorrect · correctness
- **Location:** Loadout.lua:83, 91-94.
- **Expected:** a bar slot holding a macro is exported with that macro's name and body.
- **Actual:** `readSlot` reads `local kind, id = GetActionInfo(slot)` and, for `kind == "macro"`, treats `id` as a macro index (`GetMacroInfo(id)`, `char = id > ACCOUNT_MAX`). The third return value is never read. In this client's UI source the id of a macro action is a spell ID when the third value is "spell": Blizzard_ActionBar/Shared/ActionButton.lua:1041-1043 and 1052-1054 (`actionType == "macro" and subType == "spell"` then `id == arg1` against the spell ID of SPELL_ACTIVATION_OVERLAY_GLOW_SHOW), and UpdateSpellAlert passes the same id to `C_SpellActivationOverlay.IsSpellOverlayed(id)` for both "spell" and "macro".
- **Failing condition:** any bar slot with a macro that currently resolves to a spell. A large spell ID gives `GetMacroInfo(id) == nil`, so the slot is exported as "leave alone" and the macro is missing from the bars of the receiving toon. A spell ID at or below 150 that happens to be a used macro index exports a different macro for that slot.
- **Standard entry:** S-15 (touch point follows its source contract), general correctness.
- **Root cause:** the return contract of GetActionInfo for macro actions was assumed to be (kind, macro index).
- **Evidence:** the Blizzard lines above; tests/test_loadout.lua:7 stubs `GetActionInfo` as `return a.kind, a.id` with a macro index, so the suite cannot see it.
- **Reproduction (harness, with a stub that returns the spell ID as the Blizzard code reads it):** `slot 1 -> false (left alone)` for id 25306; `slot 2 -> CharM / /x13` for id 133 (the 13th character macro instead of the account macro on the slot).
- **Safeguards checked:** the secret check at L85 and the `not name` fallback at L93 keep it from raising an error; nothing corrects the identity.
- **Confidence:** Strong inference (UI source; not run in the game).
- **Impact:** exports and team sends silently lose or swap macro slots. The part is off by default.
- **Recommended correction:** read the third return value; when it is not a plain macro index, identify the macro by the slot's name (`C_ActionBar.GetActionText(slot)`, already used at ActionBars.lua:238) and look the index up by name. Add a test whose stub returns ("macro", spellID, "spell").
- **Effort:** S. **Regression risk:** Low.

### B-F2 · Medium · Incorrect (stale assumption) with Doc Drift · correctness
- **Location:** Heals.lua:1-2 (premise), Indicators.lua:35-39 (source choice), README.md:57 and 323.
- **Expected (README:57):** "On clients without them (WoW Forever), the team's own healers running HaploBox announce their heals instead".
- **Actual:** the Forever UI source documents `UnitGetIncomingHeals` (Blizzard_APIDocumentationGenerated/UnitDocumentation.lua, `SecretReturns = true`) and Blizzard's own frames call it (Blizzard_UnitFrame/Shared/CompactUnitFrame.lua:1186-1187). Indicators.lua uses the team's announcements only when the global is absent ("only where the API does not exist"). On the one supported client the global exists, so the "I" messages that Heals.lua sends (`teamSendHeals` on by default) are received and stored but never drawn.
- **Failing condition:** always on WoW Forever 1.60.1 if the documented function is present at run time.
- **Standard entry:** S-14 (no old paths), S-16 (docs say what the code does now).
- **Root cause:** the module was written on the assumption that the client lacks the API; the assumption was never re-checked against the UI source.
- **Evidence:** the lines above. Tests force the announcement path by setting `UnitGetIncomingHeals = nil` (tests/test_heals.lua:26, 241; tests/test_indicators.lua:46), so they pass on a path the client does not take.
- **Safeguards checked:** docs/code-review-2026-12-04.md lists this only as an open owner run-time check, not as fixed.
- **Confidence:** Strong inference for the API being present; Unable to verify whether its result is secret in combat (then the bar shows whatever the game's value gives, and the announcements could add information the client hides).
- **Impact:** addon traffic and a module with no visible effect; the README describes behaviour the client does not show.
- **Recommended correction:** one in-game check (`/dump UnitGetIncomingHeals` and a heal in combat). Then either retire Heals.lua with its message kind, tests and README text, or, if the owner wants the announcements where the game's value is secret, make that the documented rule and choose the source per value instead of per global.
- **Effort:** S for the check, M for either outcome. **Regression risk:** Low.

### B-F3 · Medium · Partial · performance
- **Location:** ActionBars.lua:288-291, 715-718.
- **Expected (S-10):** bounded work per event burst.
- **Actual:** ACTIONBAR_UPDATE_COOLDOWN, ACTIONBAR_UPDATE_USABLE, ACTIONBAR_UPDATE_STATE, UPDATE_SHAPESHIFT_FORM and PLAYER_ENTERING_WORLD each call `paintAll()`, which first runs `indexSlots()` (rebuilds the slot index and calls `pcall(C_ActionBar.EnableActionRangeCheck, s, true)` per button, L281) and then repaints every button of every active bar. These events fire several times per cast and per global cooldown. There is no coalescing, and a cooldown event does not need the slot index or the icon, count, key and usable state.
- **Standard entry:** S-10.
- **Evidence:** the registrations above; Meters.lua:607-612 (`paintSoon`) shows the coalescing pattern already used in this unit.
- **Reproduction:** not measured; the cost follows from the code path (up to 96 buttons with about ten API calls each, per event, on each of five clients).
- **Confidence:** Strong inference (cost not measured).
- **Impact:** frame time in combat on a multi-client machine.
- **Recommended correction:** call `indexSlots()` only when slots or paging change; on cooldown, usable and state events update only that aspect; coalesce repeated events to one repaint per frame.
- **Effort:** M. **Regression risk:** Medium (tests pin the repaint behaviour).

### B-F4 · Medium · Undocumented · security / compliance
- **Location:** Loadout.lua:779-809 (receive and accept), 792 (popup text); docs/compliance.md (no row).
- **Expected (S-6):** a message that makes another client act has a row in the feature inventory of docs/compliance.md.
- **Actual:** kind "L" lets a team member in the group place macros with any body of up to 255 bytes on another toon, put them on its bars and rebind up to 1000 keys to any command. README.md:324 documents the feature; docs/compliance.md has rows for "Send profiles", "Team list" and "Spell macro picker" but none for this send. The consent popup lists counts per category (`rowsFor(...)` labels, L792), not the macro bodies or the commands.
- **Failing condition:** always (documentation); the hostile case needs a modified client on a team member's account.
- **Standard entry:** S-6, S-7.
- **Evidence:** `grep -n -i loadout docs/compliance.md` has no hit.
- **Safeguards checked:** whisper-only channel, team-and-group sender check on receipt and on Accept, replay guard, bounded assembler, schema limits in Decode, backup and undo, off by default, `loadoutTakeSent` switch.
- **Confidence:** Confirmed (documentation gap; popup content read in code).
- **Impact:** an accepted import can bind a key to a macro the receiving player never saw. The owner's decision on this remote action is not recorded.
- **Recommended correction:** add the compliance row with the owner's decision; show in the popup, or in a "details" view before Accept, the macro names with bodies and the key changes.
- **Effort:** S (row), M (details view). **Regression risk:** Low.

### B-F5 · Low · Incorrect · correctness
- **Location:** Loadout.lua:254 (`LIMIT.name = 16`), 281 (`#v > limit`), 305, 398-402.
- **Expected:** every macro the client allows can be exported.
- **Actual:** the limit is checked in bytes. The game's macro name box allows 16 letters (SharedUIPanelTemplates.xml:1845, `letters="16"`), so a name with non-ASCII characters can exceed 16 bytes. `Encode` validates its own output with `Decode` and then refuses the whole export.
- **Reproduction (harness):** a macro named with ten two-byte characters: `captured macros: 1 name bytes: 20`, `Encode -> nil damaged`; a 16-byte ASCII name encodes.
- **Standard entry:** S-9 (bounds), correctness.
- **Confidence:** Confirmed in the harness; Strong inference that the client accepts such names.
- **Impact:** one accented or Cyrillic macro name blocks export and send of everything.
- **Recommended correction:** raise the byte limit to what 16 UTF-8 letters can take (64) and adjust `LONGEST`; add the test.
- **Effort:** S. **Regression risk:** Low.

### B-F6 · Low · Partial · reliability
- **Location:** Loadout.lua:507-531 (`running = true`, `s.run()` at L522).
- **Expected:** an import that fails ends and can be started again.
- **Actual:** a step is not protected. An error inside `s.run()` leaves `running` set; every later import or undo answers "an import is still running" until /reload, and the summary and the `done` callback never run.
- **Reproduction (harness, SetBinding raising once):** `first Apply: pcall ok = false`; after the fault is gone, `second Apply ... result = false` and `printed: ... an import is still running`.
- **Standard entry:** reliability; same class as item 3 of the 2026-12-04 review.
- **Confidence:** Confirmed for the mechanism; Unable to verify which game call raises in practice (a malformed key name in a sent text is the likely one).
- **Recommended correction:** run each step under `pcall` and treat an error as `report.stopped`.
- **Effort:** S. **Regression risk:** Low.

### B-F7 · Low · Partial · security (untrusted message)
- **Location:** Lead.lua:37, 96, 196.
- **Expected (S-7):** one team member's message cannot break the feature for the team.
- **Actual:** a handover epoch is accepted up to `MAX_EPOCH` with no relation to the current time. After one message with epoch 4102444800, every later `HB.TakeLead()` sends `have + 1`, which receivers drop as malformed (`epoch > MAX_EPOCH`). The value is saved in HaploBoxTeam, so it survives /reload.
- **Reproduction (harness):** `leader after Nyra's message: Nyra epoch: 4102444800`; `Elya sends: H|4102444801|...`; `receiver's leader after H|4102444801 from Haplo: Nyra`.
- **Safeguards checked:** sender must be a team member in the group with the same roster hash; so this needs a modified client on a team account.
- **Confidence:** Confirmed in the harness.
- **Impact:** handover stops working for the whole team until saved data is edited.
- **Recommended correction:** refuse an epoch more than a small margin ahead of `HB.ServerTime()`.
- **Effort:** S. **Regression risk:** Low (tests/test_lead.lua:87 uses 4000000000 and needs adjusting).

### B-F8 · Low · Partial · reliability
- **Location:** Party.lua:1072-1078 (`bindKid`), 619 (`updateStats`), 184 (`HB.TeamDisplayName`).
- **Expected:** a row bound to a unit whose name cannot be read shows an empty label.
- **Actual:** `bindKid` guards the label (`name and ...`) but then calls `updateRow`, and `updateStats` calls `HB.TeamDisplayName(r.name)` with nil. With a shared first name word in the team (`displayPrefix` set) this raises inside the header child's OnAttributeChanged.
- **Failing condition:** `HB.UnitIdent(unit)` returns nil (UnitName is documented `SecretWhenUnitNameIdentityRestricted`, or the name is not loaded yet) and the team names share a first word.
- **Reproduction (harness):** `rebinding the row: ok = false Party.lua:184: attempt to index local 'name' (a nil value)`. Without a shared prefix there is no error.
- **Confidence:** Confirmed for the mechanism; Weak inference that a group member's name is unreadable in play.
- **Recommended correction:** return early from `updateStats` (or from `HB.TeamDisplayName`) on a nil name.
- **Effort:** S. **Regression risk:** Low.

### B-F9 · Low · Partial · performance
- **Location:** Dispels.lua:586; Cast.lua:327-328 with 316-318; Heals.lua:326.
- **Expected (S-10, S-13):** UNIT_NAME_UPDATE is filtered with `HB.IsGroupUnit` as in Party.lua:1651, Meters.lua:824, Hazards.lua:277 and Lead.lua:495.
- **Actual:** these three handlers run for every unit (nameplates, targets, pets). Dispels runs its full `update()` out of combat (plan, bar layout, attributes on every button, aura filters on every cue); Cast runs `update()` now and again after 0.2 s; Heals revalidates (cheap).
- **Evidence:** the lines above; the 2026-12-04 review fixed the same pattern in Lead (item 13).
- **Confidence:** Confirmed by reading; cost not measured.
- **Recommended correction:** add the `HB.IsGroupUnit(unit)` filter.
- **Effort:** S. **Regression risk:** Low.

### B-F10 · Low · Partial · performance
- **Location:** Party.lua:1651-1652 (`HB.LayoutPartyFrame()` on every GROUP_ROSTER_UPDATE, PLAYER_ENTERING_WORLD and group name update).
- **Expected (S-10):** a burst of roster events gives one layout.
- **Actual:** each event runs the full layout: header attributes, a rebind and `updateRow` for every row, a second `updateRow` pass in the frame refresh, and sizing of all rows (40 in the raid layout). Roster events arrive in bursts when a raid forms or members zone.
- **Confidence:** Strong inference (not measured).
- **Recommended correction:** coalesce to one layout per frame (a pending flag and `C_Timer.After(0, ...)`), keeping the immediate path for combat stale marks.
- **Effort:** S-M. **Regression risk:** Medium (many tests fire the event and read the result at once).

### B-F11 · Low · Partial · correctness (secret handling)
- **Location:** UnitFrames.lua:461; UnitKit.lua:188; Lead.lua:114, 136, 137, 162; Party.lua:698-718.
- **Expected (S-2):** a value the API documentation marks as possibly secret is checked before any test or compare.
- **Actual:**
  - UnitFrames.lua:461 `res.combo:SetValue(GetComboPoints("player", "target") or 0)`: GetComboPoints is `SecretWhenUnitPowerRestricted`; the `or` tests it. The section comment (L403-404) says nothing here compares a number, and Meters.lua:52-56 has the safe form (`orDefault`).
  - UnitKit.lua:188 `checked == false or secret(checked)` compares before the secret check (both returns of UnitInRange are `SecretReturns`).
  - Lead.lua:114, 136, 137, 162 use `UnitIsGroupLeader(...)` (`SecretWhenUnitIdentityRestricted`) directly in conditions, while `crown()` in the same file and UnitFrames.lua:194-195 use `pcall` plus `secret()`.
  - Party.lua:698-718 compares aura fields (`duration >= ...`) and relies on the outer `pcall` instead of a check; Auras.lua:24-63 has the checked reader.
- **Failing condition:** the value is secret for that unit at that moment (own combo points, a party member's leader flag, an aura field in combat).
- **Safeguards checked:** module event handlers run under `pcall` in Core.lua:1940-1943, so an error is logged to debug and the paint is skipped, not shown to the player.
- **Confidence:** Weak inference (whether these values are secret for these units in play was not verified).
- **Recommended correction:** use the existing helpers (`HB.Read`, `HB.Call`, `secret()` first; for combo points pass the value through as Meters' `orDefault` does).
- **Effort:** S. **Regression risk:** Low.

### B-F12 · Low · Partial · reliability (saved data)
- **Location:** Loadout.lua:541 onward (`HaploBoxCharDB.loadoutBackup` is only type-checked as a table before its fields are walked); SpellMacros.lua:103-105, 120, 132-137 (`HB.db.spellMacros[toon]` and its values are used as a table of strings without a check).
- **Expected (S-9):** saved data is validated before use.
- **Failing condition:** a hand-edited or damaged saved file; `name:lower()` at SpellMacros.lua:133 or a `pairs` on a non-table then raises.
- **Confidence:** Strong inference (not reproduced).
- **Recommended correction:** shape checks on load of both tables, dropping what does not fit.
- **Effort:** S. **Regression risk:** Low.

## 5. Code-health assessment

| Check | Rating | Scope and method | Evidence | Negative evidence and limits |
|---|---|---|---|---|
| Stack idioms | Good | All 22 files read | Lua 5.1 only; locals by default; secure templates, state drivers and the group header used as the game intends; `pcall` around optional APIs | Not linted in this review |
| Dead and stale code | Needs work | All files; export script | Heals.lua display path unreachable on this client (B-F2); ActionBars.lua:709 loops over a one-item list | No unused export found beyond the five recorded macro entry points |
| Stale assumptions | Needs work | API claims checked against the UI source | UnitGetIncomingHeals premise (B-F2); GetActionInfo macro id (B-F1); 16-byte macro names (B-F5) | Other checked claims held (UnitCastingInfo positions, PromoteToLeader with a token, macrotext, binding contexts) |
| Duplication | Acceptable | All files | Two aura readers (Party.lua:698-718, Auras.lua:24-63); three "is this the leader's unit" styles in Lead.lua | Spell-name and unit helpers are shared (roadmap R011) |
| Parallel paths | Acceptable | All files | Header mode and direct mode rows in Party.lua (documented switch `teamHeader`); two heal sources (B-F2) | No second implementation of bars, cast reading or frame hiding found |
| Over-engineering | Acceptable | All files | Meters docking (Meters.lua:300-357, 614-691) is a large share of the file for three windows; Loadout's self-check of Encode by Decode is cheap and useful | The owner asked for both features (README:126-128) |
| Under-structure | Needs work | File sizes and function lengths | Party.lua is about 1,700 lines with layout, rows, header, away rows, parking and events in one file; `HB.LayoutPartyFrame` spans over 100 lines | Row add-ons are already split out through HB.RowHooks |
| Unsafe or incomplete code | Acceptable | Focus areas S-2, S-3, S-7 | B-F4, B-F6, B-F7, B-F11 | No protected call without a combat guard found; sender checks present for every message kind of this unit |
| Deprecated and removed APIs | Good | API names checked in the UI source where non-obvious | C_UnitAuras, C_Spell, C_SpellBook, C_ActionBar, C_DamageMeter, C_RestrictedActions used with existence checks | Engine functions without generated documentation (GetActionInfo, SetBinding) were checked only through Blizzard call sites |
| Modularity and coupling | Good | Export script; module registration | One module per file; cross-file calls go through HB.* helpers listed in code-rules; HB.RowHooks decouples row add-ons | UnitKit.lua also carries a world-map helper (K.PlayerMapPosition, L690-700) |
| Folder layout and domains | Acceptable | TOC and file list | Flat root with one file per part; data split from logic (HazardData.lua) | No folders for this unit; acceptable at this size |
| Naming | Good | All files | Consistent prefixes (uf*, meter*, hazard*, decurse*), clear local names | Short names `S`, `C`, `K`, `B`, `P` at file tops need the header to read |
| Comments and docstrings | Acceptable | All files | Mostly "why" comments; exceptions in B-M2, B-M3 | No narrating or history comments found beyond those |
| Documentation quality | Acceptable | README sections against code | Detailed and honest ("not yet checked in the game"); drift in README:57 (B-F2); compliance gap (B-F4) | README is long (124 KB); only this unit's sections were read |
| Consistency | Acceptable | All files | Secret checks and UNIT_NAME_UPDATE filters applied in most places but not all (B-F9, B-F11) | Combat guards and `blizzard:` tags are consistent |
| Generated-code smells | Good | All files | One leftover loop over a single event (ActionBars.lua:709); duplicated comment lines (B-M2) | No boilerplate, placeholder or unused-parameter patterns found |

The three maintainability items with the best return are: retire or re-scope the unreachable announced-heals path once the in-game check is done (B-F2, B-M1), apply the existing secret and group-unit helpers in the few places that skip them (B-F9, B-F11), and split Party.lua along its existing internal sections (B-M5).

### Maintainability findings

**B-M1 · Dead and stale code** · Heals.lua (whole file, 1-2 premise), Indicators.lua:35-39, tests/test_heals.lua · The announced-heals path is not reachable on the supported client (see B-F2). Rule: S-14. Cost: about 330 lines of code and 343 of tests kept alive for a path the client does not take. Labels: Strong inference · Medium · Unwired. Change: after the in-game check, retire the path completely or make it the rule for secret values. Effort M. Benefit High. Regression risk Low.

**B-M2 · Comments and docstrings** · UnitKit.lua:688-689 (the doc comment of `K.WhenSafe` sits above `K.PlayerMapPosition`), UnitKit.lua:37-42 and 148-149 (overlapping comment lines), ClickBind.lua:142-145 (duplicated comment), Hazards.lua:6 ("Hazards data below"; the data is in HazardData.lua), Party.lua:156 ("still get a row": true only in direct mode; in header mode tests/test_header.lua:36-40 pins "no row for an outsider") · Rule: S-16. Cost: misleading on the next change. Labels: Confirmed · Low · Doc Drift. Change: move, merge or correct the comments. Effort S. Benefit Medium. Regression risk none.

**B-M3 · Comments and docstrings** · Party.lua:24, 1047; Auras.lua:1; Indicators.lua:2-3; Cast.lua:1; Lead.lua:1, 27 · Issue numbers ("#2", "#4", "#8", "#11", "#12", "#13") in shipped comments. Rule: S-16 (no plan labels or decision numbers). README:524 uses the same numbers for the design notes, so they may count as citations. Labels: Confirmed · Low · Ambiguous. Change: owner decides; remove from code comments if they are plan labels. Effort S. Benefit Low. Regression risk none.

**B-M4 · Consistency** · UnitKit.lua:609-610 (`f.hbHidden = true` on a game frame), ClickCast.lua:253-256 (`f.hbmenu` on game unit frames) · Rule: S-4 (no fields on game frames unless the contract records them); the contracts cast-bars-hide and unit-frames-hide do not record these fields, and the same file keeps parked frames in a side table (`parkedFrom`). Cost: an exception to a mandatory rule that is not traceable. Labels: Confirmed · Low · n/a (convention). Change: side tables keyed by frame, or record the fields in the contracts. Effort S. Benefit Medium. Regression risk Low.

**B-M5 · Under-structure** · Party.lua (about 1,700 lines) · Layout, row painting, the secure header, away rows, parking of the game's frames and event routing share one file and many upvalues. Rule: code-health (cohesion). Cost: every team-frame change touches the largest file of the unit. Labels: Confirmed · Low · n/a (convention). Change: split along the existing section banners (row painting; header and binding; Blizzard parking). Effort L. Benefit Medium. Regression risk Medium.

**B-M6 · Duplication** · Party.lua:698-718 and Auras.lua:24-63 · Two readers of a unit's auras with different secret handling (see B-F11). Rule: S-13. Labels: Confirmed · Low · Parallel. Change: the buff line uses the checked reader. Effort S. Benefit Medium. Regression risk Low.

**B-M7 · Modularity** · UnitKit.lua:690-700 · `K.PlayerMapPosition` is a map helper in the unit frame kit. Labels: Confirmed · Low · n/a (convention). Change: move to Core.lua or the map module with its code-rules row. Effort S. Benefit Low. Regression risk Low.

**B-M8 · Generated-code smells** · ActionBars.lua:709-713 · A loop over a one-item event list. Labels: Confirmed · Low · n/a (convention). Change: a plain `RegisterEvent`. Effort S. Benefit Low. Regression risk none.

**Note for the standard (not a code finding):** S-10 cites `HB.Coalesce` as the helper; the repository has no such function. Coalescing is done ad hoc (Meters.lua:607-612).

## 6. Testing assessment

**What the tests exercise.** 561 behaviour tests for this unit run the real files against stubbed game APIs: combat guards (stubs raise on protected calls in combat), secret traps for meters and health, header binding in and out of combat, message sender checks, Loadout round trips, backup and undo, handover ordering, and the Blizzard touch-point contracts. Coverage of logic is broad.

**What they cannot catch.** Anything that depends on what the client really returns: the tests' stubs encode the same assumptions as the code. Three findings sit exactly there: the GetActionInfo stub returns a macro index (B-F1), the heal tests delete `UnitGetIncomingHeals` to reach the path under test (B-F2), and no stub marks combo points, the leader flag or range results secret (B-F11). Cost per event is not measured anywhere (B-F3, B-F9, B-F10). Taint cannot be tested outside the game.

**Missing test per finding.**

| Finding | Missing test |
|---|---|
| B-F1 | Capture with `GetActionInfo` returning ("macro", spellID, "spell") keeps the slot's macro |
| B-F2 | Indicators with the API present and returning nil or a secret; a contract entry that pins the API's presence in the UI source |
| B-F3 | A call counter on `C_ActionBar` reads for one ACTIONBAR_UPDATE_COOLDOWN |
| B-F4 | The popup text names the macros and key changes |
| B-F5 | Encode of a 16-letter non-ASCII macro name |
| B-F6 | A step that raises ends the import and allows the next |
| B-F7 | An epoch far ahead of the server time is refused |
| B-F8 | A header row bound to a unit with an unreadable name, with a shared name prefix |
| B-F9 | UNIT_NAME_UPDATE for "nameplate1" does not run the Dispels or Cast update |
| B-F10 | Five GROUP_ROSTER_UPDATE events in one frame give one layout |
| B-F11 | Secret traps for GetComboPoints, UnitIsGroupLeader and UnitInRange's second value |
| B-F12 | Login with a damaged `loadoutBackup` and `spellMacros` |

## 7. Coverage ledger

| File | Coverage | Notes |
|---|---|---|
| UnitKit.lua | read | secret painters, hide and park paths traced to callers |
| Party.lua | read | bindKid and layout paths traced; one case reproduced (B-F8) |
| UnitFrames.lua | read | secret flags of every unit API used were looked up |
| CastBars.lua | read | no finding |
| ActionBars.lua | read | event registrations traced to paintAll |
| Auras.lua | read | no finding; per-second scan noted, not measured |
| Buffs.lua | read | no finding |
| Indicators.lua | read | heal source traced (B-F2) |
| Heals.lua | read | premise checked against the UI source |
| Dispels.lua | read | event cost (B-F9) |
| ClickCast.lua | read | attribute writes are out of combat and restored; field on game frames (B-M4) |
| ClickBind.lua | read | no finding |
| Cast.lua | read | name embedding in macro conditions checked: the name must match a group unit, no finding |
| Lead.lua | read | handover traced and reproduced (B-F7); PromoteToLeader with a unit token matches Blizzard's own use |
| SpellMacros.lua | read | macro body validation checked; saved data (B-F12) |
| SpellbookPages.lua | read | no finding |
| Meters.lua | read | secret handling checked line by line; no finding |
| Hazards.lua | read | no finding beyond the comment in B-M2 |
| HazardData.lua | read | data only; spell IDs not verified against game data |
| Pets.lua | read | no finding |
| Death.lua | read | sender policy traced to Core.lua; matches docs/compliance.md; no finding |
| Loadout.lua | read | sender, replay and schema checks traced; three cases reproduced (B-F1, B-F5, B-F6) |
| tests/test_*.lua of this unit (27 files) | sampled | searched for coverage of each candidate; test_loadout, test_lead, test_header opened in part |
| tests/stubs.lua, tests/blizzard/contracts.json | sampled | only the entries named above |
| Core.lua, Style.lua, Unlock.lua, Profiles.lua | sampled | out of this unit; read where a finding depended on them |
| docs/cleanup-audit-*.md | not examined | only the 2026-12-04 code review and the roadmap backlog were checked for already-recorded items |
| Run-time behaviour in the game, taint | not examined | no game client in this review |
