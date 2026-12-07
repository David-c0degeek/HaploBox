# Screen info research (subject 00)

Evidence for the Screen info plan. Paths: **F** = D:/repos/HaploBox-refs/clones/wow-ui-source-forever/Interface/AddOns (client source pinned at commit d9c22e3); **LP** = the installed Leatrix_Plus.lua 1.60.38 and **LM** = Leatrix_Maps.lua (ideas only, licence unknown); **EUI** = D:/repos/HaploBox/concept/EllesmereUI (ideas only, all rights reserved); **MBB** = the MBB clone (Unlicense/MIT). WoW Forever is the `camelot` game type (F/Blizzard_GlueParent/Camelot/GlueParentUtil.lua:2); it also loads mainline [Family] files unless they say `ExcludeLoadGameType camelot`. The index line numbers for Leatrix are stale; the numbers below are from the installed files.

## 1. Licences and what may be read (00.1)

| Reference | Licence | Use |
|---|---|---|
| EllesmereUIMinimap, EllesmereUIChat, EllesmereUIDataBars | all rights reserved | ideas only |
| Leatrix Plus, Leatrix Maps | unknown (treated as all rights reserved) | ideas only; their flight-time tables are not used |
| MBB | Unlicense/MIT | reusable; HaploBox prefers reparenting to MBB's method overrides |
| Syndicator, LegacyTracker | — | never opened |

## 2. Prior art in HaploBox (00.2)

- Module frame: `HB.NewModule(id, {defaults, options})` (Flights.lua:4); every module is covered by tests/test_cold_load.lua:95-125 (off makes nothing start).
- Hiding the game's Edit Mode frames: `Kit.ParkBlizzard(frame, want, changed)` and `HideBlizzard` (UnitKit.lua:572-660); used by ActionBars.lua:554 and Party.lua:1449-1450 (P021).
- Bag space `HB.BagSpace()` and the money text (Core.lua:657-680): reused by the info bar.
- Flights: `hooksecurefunc("TakeTaxiNode")` already exists (Flights.lua:85-86) for following the leader's flights; the flight timer extends this module's hook rather than adding a second one.
- Minimap today: Nodes.lua draws team gathering pins on the Minimap (`CreateFrame("Frame", nil, Minimap)` at :643) and assumes a **round** minimap (circle checks at :359 and :679). A square minimap (01) and the gatherer map (08) must teach Nodes the shape.
- Error text: Core.lua:350 writes HaploBox's own messages to `UIErrorsFrame`; hiding error text must keep these.
- Merchant: Bags.lua:905 already listens to MERCHANT_SHOW/CLOSED (bag view only). Death.lua:23-26 accepts resurrection; Quests.lua:303 handles QUEST_DETAIL; Core.lua:1301 PARTY_INVITE_REQUEST. No summon, repair, junk, trainer, loot-confirm, chat, tooltip-anchor, camera or world-map code yet.
- Unlock mode (Unlock.lua, `Unlock.PlaceWindow`) places every new movable piece.

## 3. Baseline (00.3)

`python tests/run.py` at d08cf1d: luacheck 0 warnings, syntax ok, 1160/1160 behaviour tests. The §2 table stands.

## 4. Forever APIs (00.4)

### Minimap
- `MinimapCluster` inherits `EditModeMinimapSystemTemplate` (F/Blizzard_Minimap/Mainline/Minimap.xml:3; mixin Blizzard_EditMode/Shared/EditModeSystemTemplates.lua:1792). Edit Mode replaces Hide/SetShown/SetScale/SetPoint (EditModeSystemTemplates.lua:3-19, :158, :166), so the cluster is never hidden by HaploBox: alpha 0 and mouse off, as EUI does.
- Children (Minimap.xml): ZoneTextButton :24 (Forever template Camelot/MinimapZoneTextButton.xml:3), Tracking :25 with Tracking.Button :39, IndicatorFrame :46 with MailFrame (Camelot/MinimapIndicatorFrameTemplate.xml:12), MinimapContainer :47, `Minimap` :56, ZoomIn :71 / ZoomOut :86 (hidden by default), MinimapCompassTexture :119, PlayerCoords :287.
- Calendar `GameTimeFrame` (Blizzard_Minimap/Mainline/GameTime.xml:3, Forever Camelot/GameTimeFrameTemplate.xml:3); clock `TimeManagerClockButton` (Blizzard_TimeManager/Mainline/Blizzard_TimeManager.xml:178); `AddonCompartmentFrame` (Camelot/AddonCompartment.xml:3). No instance difficulty on Forever (Camelot/MinimapInstanceDifficulty.lua:1-2).
- Mask: Forever sets `minimap:SetMaskTexture("ui-hud-minimap-frame-generic-mask")` in `UpdateMinimapConfig` (Camelot/Minimap.lua:11-47) and re-runs it on the `rotateMinimap` CVar callback (:96-97), so a square mask must be re-applied after it. `GetMinimapShape` does not exist in the source: addons (LibDBIcon) read the global when someone defines it.
- `Minimap:SetZoom/GetZoom/GetZoomLevels` (Blizzard_APIDocumentationGenerated/MinimapFrameAPIDocumentation.lua:24, :37, :301).

### System buttons
- `MicroMenuContainer` is an Edit Mode system (Blizzard_MicroMenu/Mainline/MicroMenuContainer.xml:11); Forever's `MicroMenu` and its GameRule-gated buttons (Character, Profession, Spellbook, Talent, Legacy, QuestLog, Housing, Guild, LFD, Collections, EJ, Help, Store, MainMenu): Camelot/MainMenuBarMicroMenu.xml:3, Camelot/MicroMenuContainerOverrides.lua:3-20.

### Chat
- ChatFrame1 is an Edit Mode system (Blizzard_ChatFrameBase/Mainline/FloatingChatFrame.xml:708-709); ChatFrame2-10 :739-762; temporary windows `CreateFrame("ScrollingMessageFrame", "ChatFrame"..n)` (FloatingChatFrame.lua:908); UPDATE_CHAT_WINDOWS (:308, :362).
- `ChatFrameUtil.AddMessageEventFilter` (Shared/ChatFrameFilters.lua:202); filters are skipped when the sender name is secret (`canaccessvalue`, :26-37). Whisper tab names are secret (FloatingChatFrame.lua:72-76).
- Edit box `$parentEditBox` (FloatingChatFrame.xml:555); `SetAltArrowKeyMode` (Blizzard_AutoComplete/AutoComplete.lua:174); sticky: `ChatTypeInfo[type].sticky` (Shared/ChatFrameEditBox.lua:442); fading `SetFading` (FloatingChatFrame.lua:185, :200); buttons ChatFrameMenuButton (FloatingChatFrame.xml:723), ChatFrameChannelButton (Blizzard_ChatFrame/Mainline/FloatingChatFrameVoiceChat.xml:4), QuickJoinToastButton (Blizzard_QuickJoin/QuickJoinToast.xml:31).
- Message history: `GetMessageInfo` (Shared/ChatFrameUtil.lua:792).

### Info bar, XP and reputation
- `GetFramerate` (Blizzard_FramerateFrame/Mainline/FramerateFrame.lua:13), `GetNetStats` (Blizzard_PerformanceBar/PerformanceBar.lua:60), `GetInventoryItemDurability` (Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua:1598), UPDATE_INVENTORY_DURABILITY (PaperDollInfoDocumentation.lua:444).
- `UnitXP/UnitXPMax/GetXPExhaustion` (Blizzard_StatusTrackingBar/Shared/ExpBar.lua:19-20, :128); `C_Reputation.GetWatchedFactionData` (Shared/ReputationBar.lua:52); `GetWatchedFactionInfo` not found. The two status bar containers are Edit Mode systems (StatusTrackingBar.xml:41, :49).

### Automation
- Merchant: `CanMerchantRepair`, `GetRepairAllCost`, `RepairAllItems(true)` with `CanGuildBankRepair` (Blizzard_UIPanels_Game/Mainline/MerchantFrame.lua:977-990, Vanilla/MerchantFrame.xml:317-318); selling is `C_Container.UseContainerItem` (ContainerDocumentation.lua:584-596); `ContainerItemInfo.quality` and `hasNoValue` (:766-781).
- Trainer: Blizzard_TrainerUI is load-on-demand with a Camelot override (Blizzard_TrainerUI.toc:2,7); `GetNumTrainerServices`, `GetTrainerServiceInfo`, `BuyTrainerService` (Mainline/Blizzard_TrainerUI.lua:460, :469, :876).
- Summon: CONFIRM_SUMMON (Blizzard_Game/Shared/EventRouting.lua:86), popup `CONFIRM_SUMMON` (Blizzard_StaticPopup_Game/GameDialogDefs.lua:2453), `C_SummonInfo.ConfirmSummon` (:2463), `GetSummonConfirmTimeLeft` (:2459).
- Loot confirms: LOOT_BIND_CONFIRM then popup `LOOT_BIND` calling `ConfirmLootSlot(slot)` (GameDialogDefs.lua:1467-1472); CONFIRM_LOOT_ROLL then `ConfirmLootRoll(id, rollType)` (:2562-2567).

### Interface and system
- Edit Mode: `C_EditMode.GetLayouts`, `SetActiveLayout`, EDIT_MODE_LAYOUTS_UPDATED (EditModeManagerDocumentation.lua:60, :131, :147); account and character layout types (EditModeManager.lua:993-994).
- Errors: `UIErrorsFrame` (Blizzard_UIErrorsFrame/Mainline/UIErrorsFrame.xml:3) on UI_ERROR_MESSAGE (UIErrorsFrame.lua:6, :20); Blizzard itself unregisters and re-registers it (Blizzard_ChatFrameBase/Shared/SlashCommands.lua:1375-1380).
- Tooltip: `GameTooltip_SetDefaultAnchor(tooltip, parent)` (Blizzard_SharedXML/SharedTooltipTemplates.lua:87); a post-hook is the usual path.
- Taxi: TaxiFrame (Shared/TaxiFrame.xml:26), `TaxiNodeName`, `TaxiNodeGetType`, `NumTaxiNodes` (TaxiFrame.lua:54-138), `UnitOnTaxi`, PLAYER_CONTROL_LOST/GAINED (LossOfControlDocumentation.lua:134, :140). **No flight duration API** (TaxiMapDocumentation.lua has no time field).
- Camera: `cameraDistanceMaxZoomFactor` has a Forever settings slider (Blizzard_SettingsDefinitions_Frame/Camelot/ControlsOverrides.lua:14); the in-game maximum is checked at 06.

### World map
- `WorldMapFrame` (Blizzard_WorldMap/Blizzard_WorldMap.xml:67) is a UIPanel (Blizzard_WorldMap.lua:135) with its own maximise and minimise (:22-70); no SetMovable or SetScale in the source.
- Fade while moving: `PlayerMovementFrameFader.AddDeferredFrame(..., GetCVarBool("mapFade") ...)` (Blizzard_WorldMap.lua:389): the `mapFade` CVar turns it off.
- Coordinates: `C_Map.GetBestMapForUnit`, `C_Map.GetPlayerMapPosition` (Blizzard_WorldMapTemplates.lua:609), `MapCanvasMixin:GetNormalizedCursorPosition` (Blizzard_MapCanvas/Blizzard_MapCanvas.lua:968).

## 5. References compared (00.5)

| Feature | EllesmereUI | Leatrix | MBB | HaploBox approach |
|---|---|---|---|---|
| Square minimap | Moves Minimap out of the cluster, cluster alpha 0 and mouse off (EUI_Minimap_Apply.lua:166-185), SetParent post-hook puts it back, deferred in combat (:194-203); own mask (:311) and `GetMinimapShape` (:315-320); hides textures, not parents (the compass texture: encounter tools read facing, EllesmereUIMinimap.lua:220-232); draws its own clock and zone (EUI_Minimap_Info.lua:50-75, :180-190); calendar and mail kept (Apply:158, :859-872) | MinimapModder (LP:13862): replaces `GetMinimapShape` (:13867), mask re-applied from a post-hook (:15048-15070), keeps and themes the game's header (:15174-15189), cluster re-anchored after combat (:14997-15012) | — | EllesmereUI's model: Minimap moved into a HaploBox holder, cluster alpha 0, textures hidden, own clock and zone text; the game's Tracking, Calendar and Mail widgets re-anchored and themed (Leatrix); mask re-applied after `UpdateMinimapConfig`; all out of combat |
| Button collection | Scans minimap children and LibDBIcon10_ names (EUI_Minimap_Buttons.lua:324-343), reparents into a panel (EUI_Minimap_Flyout.lua:336), skips protected buttons in combat (:235, :277), watches Show/Hide by post-hooks (Buttons:230-265) | MinimapButtonBag via LibDBIcon only (LP:14892-14905) | Overrides Show/Hide/SetPoint/ClearAllPoints on other addons' frames (MBB.lua:1830-2050, rejected); ignore list (:107-158), pcall-guarded scan with a LibDBIcon fallback (:2472-2516), scans deferred in combat (:2518-2593), pinning | LibDBIcon first, then a guarded child scan with an ignore list (MBB idea); reparent and post-hooks only, never another addon's methods; out of combat |
| Info and data bars | EllesmereUIDataBars blocks: durability (Blocks/Stats.lua:538-579), bags (Blocks/Bags.lua:40-120), fps/ms (Stats.lua:301-510), gold (Blocks/Gold.lua:123), XP/rep (Blocks/XPRep.lua:78-196); minimap coords on a 0.5 s ticker (Info.lua:163-177) | — | — | One event-driven info bar under the minimap, reusing `HB.BagSpace` and the money text; own XP and reputation bars with the game's status bars parked while on |
| Chat | Engine draws its own message frames over invisible Blizzard ones (EllesmereUIChat_Engine.lua:1-30, :969); never hooks `FCF_*`; skin, tabs and sidebar separate; history saved at logout, secret values dropped (EllesmereUIChat_SessionHistory.lua:145, :585-590); copy via `GetMessageInfo` under pcall (EUI_Chat_Links.lua:57) | NoChatFade `SetFading(false)` plus an `FCF_OpenTemporaryWindow` hook (LP:10595-10608); NoStickyChat sets only WHISPER, BN_WHISPER, CHANNEL sticky to nil (other values taint, :10573-10577); `SetAltArrowKeyMode(false)` (:18858-18866); edit box to top (:21414-21432); RecentChatWindow (:19323, :20382-20387); RestoreChatMessages 256 lines, `canaccessvalue` (:13657-13698) | — | Skin plus filters, no display engine; Leatrix-style direct settings; new temporary windows found from UPDATE_CHAT_WINDOWS and the frame list, not by hooking `FCF_*`; history and copy read `GetMessageInfo` under pcall and drop secret values |
| Automation | — | AutoSellJunk ticker of `UseContainerItem`, Shift skips, stops on UI_ERROR_MESSAGE (LP:9689-9737); repair guild then own (:9760-9796); summon with combat and `CanTeleport` checks (:5606-6080); NoConfirmLoot `ConfirmLootRoll`, `ConfirmLootSlot`, `SellCursorItem`, mail lock (:6095-6139); train all loops `BuyTrainerService` (:17899-17912) | — | Same event-driven, combat-checked behaviour in HaploBox's own code, each its own switch, Shift skips |
| Interface and system | — | Edit Mode layout by name, waiting for EDIT_MODE_LAYOUTS_UPDATED on a cold login (LP:4556-4584); HideErrorMessages replaces UIErrorsFrame's OnEvent with an allowlist (:10806-10825, rejected); tooltip anchor by `GameTooltip_SetDefaultAnchor` post-hook (:20712-20725); flight times from shipped crowd-sourced tables per faction (:16638-16655, :17382-17403); max zoom `SetCVar("cameraDistanceMaxZoomFactor")` (:18607-18610) | — | Layout by name with the same wait; errors by unregistering UI_ERROR_MESSAGE from UIErrorsFrame and showing an allowlist through HaploBox's own line (HaploBox's own messages stay); tooltip post-hook; flight times measured by HaploBox per route (no shipped data); camera CVar |
| World map | — | Coords on a child of `WorldMapFrame.ScrollContainer` (LM:8021, :7028, :8951); no fade = `mapFade` CVar (:8620-8631); move: drag hooks plus its own mover calling `SetPoint` from cursor deltas, secret values refused (:8345-8416), gated by `not InCombatLockdown() or not WorldMapFrame:IsProtected()` (:12816-12817) with an after-combat queue (:12828-12840); scale `SetScale` re-applied after `SynchronizeDisplayState` (:7474-7492) | — | Same design in HaploBox's own code; parts off by default while Leatrix Maps is loaded (D010) |

Common rules from all references: post-hooks only; reparent, never override another frame's methods; hide textures, not their parents; never hook `FCF_*`; gate on `InCombatLockdown()`/`IsProtected()` and finish on PLAYER_REGEN_ENABLED; drop secret values.

## 6. Capability discovery (00.6)

Live inventory (this session, 2026-12-07):
- Skills: the c0degeek set (wow-addon-repair is for addons a patch broke, weakaura-repair for WeakAuras) and multibox-team-setup (copies Leatrix Plus settings between toons; affected when Leatrix Plus is uninstalled at 06.4). None builds UI features. Reject.
- MCP servers connected: claude-artifacts, claude.ai Claude Docs, jcodemunch, tui-mcp; Figma, Sentry, Exa, Gmail, Google Calendar and Google Drive unauthenticated. None concerns WoW addons. Reject.
- Plugins: c0degeek, caveman, watermarks-remover. Reject.

Web (WebSearch, standard, 2026-12-07):
- "LibDBIcon minimap button collector addon WoW Forever 2026": NytheraMinimap (https://www.curseforge.com/wow/addons/nytheraminimap, Interface 16001, button tray), Mini-Map Button Collector (https://www.curseforge.com/wow/addons/button-collector), MinimapButtonHub (https://www.curseforge.com/wow/addons/minimapbuttonhub), LibDBIcon (https://www.curseforge.com/wow/addons/libdbicon-1-0).
- "WoW Forever addon minimap square info bar chat skin 16001": SenMinimap (https://www.curseforge.com/wow/addons/senminimap, square minimap, 16001), Minimap Forever Style (https://www.curseforge.com/wow/addons/minimap-forever), FlareUI (https://www.curseforge.com/wow/addons/flareui), ForeverPlus (https://www.curseforge.com/wow/addons/foreverplus).
- Decision (D011): reject. The program goal is one all-in-one addon (roadmap); these are ideas at most, and none is needed to build the scope.

## 7. Test harness gaps (00.7)

tests/stubs.lua has a minimal Minimap (13 hits) and test_nodes.lua its own minimap fakes. Missing: MinimapCluster and its children (ZoneTextButton, Tracking.Button, IndicatorFrame.MailFrame, GameTimeFrame, TimeManagerClockButton), `SetMaskTexture`, ChatFrame1-N with edit boxes, `ChatTypeInfo`, `GetMessageInfo`, `ChatFrameUtil.AddMessageEventFilter`, MerchantFrame APIs, trainer APIs, `C_SummonInfo`, loot-confirm functions, `C_EditMode`, UIErrorsFrame events, `GameTooltip_SetDefaultAnchor`, WorldMapFrame with ScrollContainer and `GetNormalizedCursorPosition`. Each subject adds the stubs it needs to tests/stubs.lua; secret traps extend to chat names (`canaccessvalue`) and map positions.
