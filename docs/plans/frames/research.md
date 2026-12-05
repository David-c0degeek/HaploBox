# Frames plan research (subject 00)

Evidence for subjects 01-08. Paths under `wow-ui-source-forever/Interface/AddOns/` are the Blizzard UI source for WoW Forever (client 1.60.1.71139, game type camelot, a mainline-family client: TOCs use `[AllowLoadGameType mainline]` plus `[Game]` Camelot overrides). EllesmereUI (D:/repos/HaploBox/concept/EllesmereUI) is all rights reserved: ideas only, cited for what it does, never copied. Myslot (D:/repos/HaploBox-refs/clones/Myslot) is Apache-2.0.

## 00.1 Sources and licences

- EllesmereUI: all rights reserved (`license.txt:3`); own framework, no oUF, no LibActionButton (rg found none). Ideas only.
- Myslot: Apache-2.0 (`LICENSE:1-2`); bundled base64, crc32, lua-pb, LibDBIcon carry their own licences. HaploBox writes its own text format (P009) and reads Myslot only for which action types and pitfalls exist.
- Libraries considered and rejected (00.6): LibActionButton-1.0 and oUF. Their licence text could not be confirmed from WoWAce/CurseForge pages (web search 2026-12-05), and HaploBox embeds no libraries (P001, P009). EllesmereUI shows that own code covers Forever.

## 00.2 Prior art in HaploBox

- Team rows (Party.lua): `createRow` 361-449 (SecureUnitButtonTemplate, `type1=target`, `*type2=togglemenu`); builders `solid` 268, `bar` 274, `tileText` 287 (local); `sizeRow` 298-346; secret-safe painting `safe` 521, `updateHealth` 526-568 (UnitHealthMissing, UnitHealthPercent with SetFormattedText), `updatePower` 570, `updateAggro` 602, `updateRange` 623-637 (SetAlphaFromBoolean), `updateColors` 253; secure header `createHeader` 1096-1138 (NAMELIST, children pre-created); pet header 1141-1210; `HB.RowHooks` 94-107, `HB.AddRowEvent` 1502 (load time only), dispatch 1562-1573; unlock element 1452-1495.
- Kit candidates (01): `solid`, `bar`, `tileText`, `safe`, `updateHealth`, `updatePower`, `updateRange`, `updateAggro`, `updateColors`, the RowHooks/AddRowEvent dispatch and the header pre-create pattern. No status-bar builder is shared across files today.
- Cast bar: Indicators.lua `readCast` 60 (nil on a secret name), `castTick` 77, `updateCast` 86.
- Auras: `HB.ReadAuras(unit, filter)` Auras.lua:23-62 (nil when anything is secret); Dispels.lua `newCue` 191 uses `CustomAuraContainerTemplate` (the game paints, secret-safe in combat).
- Click-casting: ClickCast.lua `frames()` 109 returns only party rows and pet tiles; new frames join through `RowHooks.create`/`petCreate` (582-594); Blizzard frames through `hooksecurefunc("CompactUnitFrame_SetUnit")` 573. New unit frames need a public way in (01).
- Layout: `HB.Unlock.Register(id, el)` Unlock.lua:29; positions in `HB.layout[key]`, per window kind (`P.LAYOUTS` main/tank/healer/dps, Profiles.lua:445-467); each new key goes into the `LAYOUT` validator (Profiles.lua:415-429).
- Sharing: HB1 strings (`P.Encode`/`P.Decode` Profiles.lua:817/877, 16384 chars, 500 entries); ProfileShare batch, `HB.SplitText`, `HB.NewAssembler` (Core.lua:1114), popup `HB.UI.Ask` through `HB.AfterCombat`, backup and undo (ProfileShare.lua:277-307, 382, 415); a new comm kind goes into Core's policy table.
- Macros: SpellMacros.lua `macroBody` 51 (255 chars), `trimName` 66, `pickMacro` 84-145 (refuses in combat, checks free slots, `CreateMacro`).
- Core: `HB.NewModule` 1490, staged registrations 1413-1463, `HB.secret` 66, `HB.Clamp` 77, `HB.AfterCombat` 1593, `HB.SpellKnown` 785.
- No action bar, binding or action-slot code exists yet.

## 00.3 Baseline

`python tests/run.py`: lint 0 warnings (38 files), 949/949 behaviour tests at 231ce7b. Verification table confirmed; Desk untouched by this plan.

## 00.4 Forever API and UI source

Unit frames
- PlayerFrame, TargetFrame (with `TargetFrameToT` created at runtime, `.totFrame`, re-shows itself in its Update), FocusFrame, PartyFrame, PetFrame, ComboFrame, compact raid frames, TotemFrame and ClassPowerBar load on camelot (`Blizzard_UnitFrame/Blizzard_UnitFrame.toc`; TargetFrame.lua:733-737, 907-918).
- They are Edit Mode systems: Edit Mode replaces SetPoint, ClearAllPoints, SetScale, Hide and SetShown with Lua (`Blizzard_EditMode/Shared/EditModeSystemTemplates.lua:9-37`) and re-anchors them. EllesmereUI hides them by a deferred reparent to a hidden parent, held off while Edit Mode is open (`EllesmereUIUnitFrames.lua:23-34`); `Hide()` caused ADDON_ACTION_BLOCKED for bars (`EUI_ActionBars_Disposal.lua:22-28`). Rule for HaploBox: out of combat, UnregisterAllEvents, reparent to a hidden frame; never call the overridden Hide.
- SecureUnitButtonTemplate: `*type1=target`, `*type2=menu` with `menu-function`; `togglemenu` supported (`Blizzard_FrameXML/SecureTemplates.lua:262-310, 828-839`). Blizzard opens menus with `UnitPopup_OpenMenu(which, contextData)` (`Blizzard_UnitPopupShared/UnitPopupShared.lua:156`). The team rows already use togglemenu.
- RegisterUnitWatch/UnregisterUnitWatch: `Blizzard_RestrictedAddOnEnvironment/SecureStateDriver.lua:38-49`.

Cast bars
- `PlayerCastingBarFrame` (Edit Mode system, `Blizzard_UIPanels_Game/Mainline/CastingBarFrame.xml:468`), `PetCastingBarFrame`; no `CastingBarFrame` global. Hide by `SetUnit(nil)` (unregisters its events) or `SetAndUpdateShowCastbar(false)` (`Shared/CastingBarFrame.lua:224-280`).
- `UnitCastingInfo`/`UnitChannelInfo` returns (UnitDocumentation.lua:828-893) are secret when the spell-cast restriction applies. `UnitCastingDuration` is marked SecretReturns=true (:811-825) and StatusBar `SetTimerDuration` is marked SecretArguments=AllowedWhenUntainted (SimpleStatusBarAPIDocumentation.lua:334-343): addon code is tainted, so feeding the secret duration from addon code is **unverified** and may be refused. A Forever probe in addon context settles it (03.0), separately for channels (`UnitChannelDuration`); if refused, the existing fallback stays (Indicators.lua `readCast`: show nothing it cannot read).

Auras
- C_UnitAuras: GetAuraDataByIndex, GetAuraDataByAuraInstanceID, GetAuraSlots, GetAuraDataBySlot, GetUnitAuras (conditionally secret) (UnitAuraDocumentation.lua:190-511); UNIT_AURA updateInfo; `C_Secrets.ShouldAurasBeSecret`.
- **SecureAuraHeaderTemplate does not load on camelot** (`Blizzard_RestrictedAddOnEnvironment.toc:16-17`, classic only). The secure `cancelaura` action exists (`SecureTemplates.lua:471-487`).
- BuffFrame, DebuffFrame, ExternalDefensivesFrame load (`Blizzard_BuffFrame`).
- EllesmereUI's AuraKit builds on the 12.1 AuraContainer/CustomAuraContainerTemplate engine, which HaploBox's Dispels already uses (secret-safe in combat); Forever gotcha: a replaced aura can leave a stale cell (`EllesmereUI_AuraKit.lua:2154-2158`).

Class resources
- Combo points sit on the target: `GetComboPoints("player","target")`, `UnitPowerMax("player", Enum.PowerType.ComboPoints)`, `COMBO_TARGET_CHANGED` (`Blizzard_UnitFrame/Camelot/ComboFrame.lua:66,101`); secret when power is restricted.
- No Blizzard bar shows druid mana in forms on camelot (`Mainline/AlternatePowerBar.lua:3-5` pairs druid only with LunarPower): read `UnitPower("player", Enum.PowerType.Mana)`.
- TotemFrame loads on camelot. Which classes exist is server-side (character create lists 13); the owner's team classes settle the in-game checks.
- EllesmereUI on Forever: combo points are the only class resource (rogue, druid in cat form), plus druid mana while shapeshifted (`EllesmereUIResourceBars.lua:563-575`, `EUI_ResourceBars_ForeverDruidMana.lua`).

Raid
- `SecureGroupHeaderTemplate`, `SecurePartyHeaderTemplate`, `SecureRaidGroupHeaderTemplate` (`SecureGroupHeaders.xml:5-26`); attributes: point, columnSpacing, unitsPerColumn, maxColumns, columnAnchorPoint, showRaid/showParty/showSolo/showPlayer, nameList, groupFilter, roleFilter, sortMethod, groupBy, groupingOrder (`SecureGroupHeaders.lua:134-466`).
- `CompactRaidFrameManager` re-shows itself on group and Edit Mode state (`Blizzard_CompactRaidFrameManager.lua:298-311`); `CompactRaidFrameContainer` is an Edit Mode system. EllesmereUI hides the container by alpha 0 and scale 0.001, re-applied on OnShow (`EllesmereUIRaidFrames.lua:979-1003`).

Action bars
- Camelot uses the mainline bars: the main bar is `MainActionBar` (`ActionButton1-12`); `MainMenuBar.lua` loads only for classic (`Blizzard_ActionBar.toc:13-14`).
- Slots and bindings (`Shared/MultiActionBars.xml:49-238`, `Blizzard_FrameXML/Bindings_Camelot.xml`): main 1-12 `ACTIONBUTTON` (dynamic page); MultiBarBottomLeft page 6, slots 61-72, `MULTIACTIONBAR1`; BottomRight page 5, 49-60, `MULTIACTIONBAR2`; Right page 3, 25-36, `MULTIACTIONBAR3`; Left page 4, 37-48, `MULTIACTIONBAR4`; MultiBar5/6/7 pages 13/14/15, slots 145-180, `MULTIACTIONBAR5-7`. `SHAPESHIFTBUTTON1..`, `BONUSACTIONBUTTON1..` (pet), `ACTIONPAGE1..`. No extra action button on camelot.
- Templates: `SecureActionButtonTemplate` (`SecureTemplates.xml:4`), `ActionButtonTemplate` (visual), `ActionBarButtonTemplate` (`Mainline/ActionButtonTemplate.xml:189`), `SecureHandlerStateTemplate`. Action slot = `ID + (actionpage-1)*12`; `useparent-actionpage` reads `frame.bar` then the parent (`SecureTemplates.lua:127-131, 667-685`).
- Main bar page (`ActionBarController.lua:150-191`): vehicle, override, temp shapeshift, bonus bar (stance, stealth, forms; only on page 1), else `GetActionBarPage()`; possess has its own bar. EllesmereUI on Forever pages bar 1 with `[bonusbar:1-4]` to pages 7-10 plus `[form:N]` clauses for powershifting, no skyriding, no extra action button (`EUI_ActionBars_Paging.lua:100-205`).
- Stance (`GetNumShapeshiftForms`, `GetShapeshiftFormInfo`, `CastShapeshiftForm`) and pet (`NUM_PET_ACTION_SLOTS = 10`, `GetPetActionInfo`, secure `type="pet"`) (`Shared/StanceBar.lua`, `Shared/PetActionBar.lua`, `SecureTemplates.lua:370-377`). EllesmereUI keeps Blizzard's stance and pet buttons.
- Hiding: bars are Edit Mode systems with overridden Hide/SetShown; `MultiActionBar_Update`, `ValidateActionBarTransition` and PLAYER_REGEN re-show them (`MultiActionBars.lua:81-101`, `ActionBarController.lua:221-227`, `ActionBar.lua:284-289`). EllesmereUI reparents bars to a hidden frame and silences Blizzard's buttons (unregister events, `statehidden`) (`EUI_ActionBars_Disposal.lua:37-49`).
- Bindings: `GetBindingKey`, `SetOverrideBinding`, `SetOverrideBindingClick`, `ClearOverrideBindings`, `SetBinding(key, cmd, context)`, `SaveBindings(GetCurrentBindingSet())`, `Enum.BindingSet`. EllesmereUI binds keys as overrides on one owner frame; native commands for most slots, click routing only for its own paged bars (`EUI_ActionBars_Keybinds.lua:21-43`).
- Display: `C_ActionBar.GetActionCooldown` (table, can be secret), `...Duration` variants, `GetActionCharges`, `IsUsableAction`, `IsActionInRange` with `EnableActionRangeCheck` and `ACTION_RANGE_CHECK_UPDATE`, `GetActionTexture`, `HasAction`, `GetActionDisplayCount` (`ActionBarFrameDocumentation.lua`). The old globals are deprecation wrappers behind a CVar: use C_ActionBar (P020). EllesmereUI never reads `btn.action` in combat (secret, taints) (`EUI_ActionBars_Range.lua:39-40`).

Macros, cursor, slots
- `MAX_ACCOUNT_MACROS = 120`, `MAX_CHARACTER_MACROS = 30` (MacroConstantsDocumentation.lua:10-11); `CreateMacro`, `EditMacro`, `DeleteMacro`, `GetNumMacros`, `GetMacroInfo`, `PickupMacro`.
- `PickupAction`, `PlaceAction`, `C_ActionBar.PutActionInSlot`, `C_Spell.PickupSpell` (the global `PickupSpell` is gone), `C_Item.PickupItem`, `ClearCursor`, `GetCursorInfo`, `GetActionInfo`.

Secrets
- `UnitHealth` always secret; `UnitHealthMax`, `UnitPower`, `UnitPowerMax`, `UnitHealthPercent`, `UnitHealthMissing` secret or conditionally secret; StatusBar `SetMinMaxValues`/`SetValue` accept secrets from addon code (`SimpleStatusBarAPIDocumentation.lua:229-232, 355-358`). Other units' max power is secret: EllesmereUI's "hide empty power" uses a clip trick (`EUI_UnitFrames_ForeverEmptyPower.lua:9-13`).

## 00.5 Comparison and approach per subject

- 01 kit: HaploBox's own team frame code is the base (it already handles secrets, headers and hooks). EllesmereUI's engine idea worth taking: per-unit event routing with `RegisterUnitEvent` and one repaint per frame.
- 02 frames: own secure unit buttons with RegisterUnitWatch; menus by `togglemenu` as the team rows; Blizzard frames hidden by reparent out of combat (not while Edit Mode is open).
- 03 cast bars: one builder; the in-combat duration path (`UnitCastingDuration`/`UnitChannelDuration` into `SetTimerDuration`) only if the 03.0 probe proves addon code may do it, else the existing fallback; hide Blizzard's by `SetUnit(nil)`.
- 04 auras: game-painted aura containers (CustomAuraContainerTemplate) for display in combat; right-click cancel only out of combat (D005, mechanism unverified until 04.3).
- 05 resources: combo points (rogue, druid cat form) and druid mana in forms; other classes only if the owner's team shows a need (TotemFrame exists).
- 06 raid: SecureRaidGroupHeaderTemplate per group (EllesmereUI: 8 group headers); Blizzard's raid manager and container silenced and hidden.
- 07 bars: own buttons from `ActionBarButtonTemplate`/`SecureActionButtonTemplate`, paged by a state driver (bonus bars, possess, override, vehicle, `[form:N]` clauses); keys as override bindings on one owner frame, read from Blizzard's binding names; stance and pet bars own buttons on secure types (`CastShapeshiftForm` path for stance needs a check: stance buttons are SecureFrameTemplate, not action buttons).
- 08 sharing: Myslot's lessons: place spells by ID then name, skip unknown ones with a report; macros matched by name and body (CreateMacro re-sorts indexes); account or character pool by origin with limits; bindings set per key then one SaveBindings; backup before apply; clear only if asked. Myslot's gap: no combat check during its async import; HaploBox stops and reports if combat starts mid-import.

## 00.6 Capability discovery

Rung 1 (installed skills): pair-programming, pre-mortem, captain-hindsight, cleanup-audit, wow-addon-repair (patch repair, not new frames): nothing that builds frames. Rungs 2-4 (plugins, MCP, CLI): none relevant beyond what earlier plans rejected (third-party WoW skills untrusted, retail-only). Rung 5 (web): LibActionButton-1.0, oUF: rejected (embedded libraries, licence not confirmed). Nothing set up.

## 00.7 Test harness gaps

Stubs to add (tests/stubs.lua): `GetBindingKey`, `SetOverrideBinding(Click)`, `ClearOverrideBindings`, `SetBinding`, `SaveBindings`, `GetCurrentBindingSet`; `GetActionInfo`, `HasAction`, `C_ActionBar` (cooldown, usable, range, texture, count), `PickupAction`, `PlaceAction`, `C_Spell.PickupSpell`, `C_Item.PickupItem`, `ClearCursor`, `GetCursorInfo`; macros (move the local stubs of tests/test_spell_macros.lua into stubs.lua, add `EditMacro`, `DeleteMacro`, `GetMacroInfo`); `SecureActionButtonTemplate` attributes; `GetComboPoints`; `UnitCastingDuration` and `SetTimerDuration`; hidden-frame reparenting of Blizzard frames (PlayerFrame, TargetFrame, FocusFrame, PlayerCastingBarFrame, BuffFrame, MainActionBar, MultiBar*, StanceBar, PetActionBar, CompactRaidFrameManager/Container) as stub frames. Secret traps extend to cast times, combo points and action cooldowns.
