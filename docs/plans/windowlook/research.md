# Window look: research (read-only)

Sources: Forever UI source at D:/repos/HaploBox-refs/clones/wow-ui-source-forever/Interface/AddOns (paths below relative to it). Forever = game type camelot, family mainline (tests/blizzard/check.py:47-48, 200), so `[Game]` = Camelot/, `[Family]` = Mainline/. Frame-to-file resolution used check.py's own `loaded_files()` so only files Forever loads count. LocalMind tools were not available in this session.

## 0. Helper today
- `HB.WindowSkin.Apply(frame, spec)` (WindowSkin.lua:133): `spec.art` paths all required, `spec.extra` optional, `spec.title` font; path lookup is by dotted parentKey (`find`, :15). Re-paints on OnShow (:81), deco child frame under the window, AnchorSafe (:25). It cannot reach unnamed textures and has no tab/button/scrollbar/dropdown support.
- QuestWindows.lua:21 skins QuestFrame, GossipFrame, QuestLogPopupDetailFrame, LegacySystemFrame (LoD via ADDON_LOADED :39). One module, one switch.
- Template facts (Blizzard_SharedXML/Mainline/SharedUIPanelTemplates.xml): PortraitFrameBaseTemplate :566 = NineSlice + PortraitContainer + TitleContainer.TitleText, **no Bg**; PortraitFrameTexturedBaseTemplate :624 adds Bg + TopTileStreaks; PortraitFrameTemplate :658; PortraitFrameFlatBaseTemplate :645 (Bg is a FlatPanelBackgroundTemplate frame, no streaks); ButtonFrameBaseTemplate :687 (Bg, TopTileStreaks); ButtonFrameTemplate :711 adds Inset (InsetFrameTemplate :389 = Bg + NineSlice); DefaultPanelBaseTemplate :478 / DefaultPanelTemplate :528 / DefaultPanelFlatTemplate :549. So the QuestWindows PANEL spec fits ButtonFrameTemplate and PortraitFrameTemplate as is (Inset parts are `extra`).

## 1. Inventory (not yet skinned)
Fit: A = PANEL spec as is; A- = drop/adjust parts (spec only); B = needs helper extension; C = custom art, own spec or leave. LoD = LoadOnDemand per TOC.

| Window | Addon / file:line (Forever) | Template | LoD | Fit | HaploBox touch / notes |
|---|---|---|---|---|---|
| CharacterFrame (paperdoll, reputation, currency, skills, PvP tabs) | Blizzard_UIPanels_Game/Camelot/CharacterFrame.xml:403 | PortraitFrameBaseTemplate (no Bg/Streaks) | no | B | Art in unnamed textures (LeftPaneHost atlas UI-Character-Info-General-BG, RightPaneHost Stat-BG, :424-470); StoneBg, ClassBackground keyed. Mode tabs = LargeSideTabButtonTemplate (:574-599). ReputationFrame Camelot/ReputationFrame.xml:197, PaperDollFrame Camelot/PaperDollFrame.xml:403, TokenFrame Blizzard_TokenUI/Camelot/Blizzard_TokenUI.xml:160 are children (parent=CharacterFrame). Minimap.lua:495 opens it. |
| PlayerSpellsFrame (spellbook, talents, spec) | Blizzard_PlayerSpells/Camelot/Blizzard_PlayerSpellsFrame.xml:4 | PortraitFrameTemplate + TabSystem | yes (PlayerSpellsFrame_LoadUI, Bootstrap.lua:3) | A + B (TabSystem) | SpellbookPages, TrainingTab, ClickBind.lua:339, SpellMacros.lua:309 hook/anchor it. Size switches spellbook/talents (:6-10). |
| FriendsFrame (friends, recent allies) | Blizzard_FriendsFrame/Camelot/FriendsFrame.xml:390 | ButtonFrameTemplate + own title FriendsFrameTitleText | no | A (title path differs: TitleContainer.TitleText still exists from template) | Tabs via FriendsTabHeader.TabSystem (:411). |
| Who list | Blizzard_GroupFinder_VanillaStyle/Mainline/WhoList.xml (tab 3 of LFGParentFrame) | — | yes | with LFG | FriendsFrame.lua:1358 routes Who to LFGParentFrame. |
| LFG: PVEFrame or LFGParentFrame | Blizzard_GroupFinder/Mainline/PVEFrame.xml:67 (PortraitFrameTemplate, Inset, PanelTabButtonTemplate tabs :165-183); Blizzard_GroupFinder_VanillaStyle/Mainline/Blizzard_LFGVanilla_ParentFrame.xml:30 (custom) | — | PVE no; Vanilla yes | A / C | Which one Forever shows is a runtime choice: `C_LFGList.GetPremadeGroupFinderStyle()` (Blizzard_Game/Shared/Game.lua:74-91). Check in game. PVPUIFrame (Blizzard_PVPUI/Mainline/Blizzard_PVPUI.xml:901) is a PVEFrame child, LoD. |
| RaidParentFrame / RaidFrame | Blizzard_RaidFrame/Mainline/RaidFrame.xml:95 / :138 | ButtonFrameTemplate | no | A | RaidFrame is re-parented by ClaimRaidFrame. |
| CommunitiesFrame (guild, communities) | Blizzard_Communities/CommunitiesFrame.xml:303 | ButtonFrameTemplateMinimizable | no (TOC has no LoadOnDemand) | A + B (RightSideTab tabs) | Guild dialogs: GuildControlUI (TranslucentFrameTemplate, LoD), CommunitiesGuildLogFrame (Translucent) = C. Secure add dialogs in Blizzard_CommunitiesSecure/CommunitiesAddDialog.xml:6 (GamepadSecureBaseDialogTemplate): leave. |
| ChannelFrame | Blizzard_Channels/Mainline/ChannelFrame.xml:5 | ButtonFrameTemplate (+LeftInset/RightInset) | no | A | |
| AchievementFrame | Blizzard_AchievementUI/Mainline/Blizzard_AchievementUI.xml:1518 | BackdropTemplate, custom | yes | C | Background :1535, own borders. |
| CollectionsJournal | Blizzard_Collections/Shared/Blizzard_Collections.xml:4 | PortraitFrameTemplate | yes | A + B (tabs) | Collections TOC allows mainline, so it loads on Forever; CollectionsSpellButtonTemplate is SecureFrameTemplate (Blizzard_CollectionTemplates.xml:64): do not touch buttons. |
| EncounterJournal | — | — | — | absent | Blizzard_EncounterJournal TOC AllowLoadGameType standard, classic: not on Forever. ForeverDungeonJournal (own frames) replaces it. |
| CalendarFrame | Blizzard_Calendar/Mainline/Blizzard_Calendar.xml:5 | custom named textures | yes | C | |
| MailFrame / OpenMailFrame | Blizzard_MailFrame/MailFrame.xml:277 / :900 | ButtonFrameTemplate | no | A | Uses ScrollFrameTemplate (SecureUIPanelTemplates.xml:24) scrollbars. |
| MerchantFrame | Blizzard_UIPanels_Game/Mainline/MerchantFrame.xml:94 | ButtonFrameTemplate | no | A | Vendor.lua sells/repairs, no frame change. |
| TradeFrame | Blizzard_UIPanels_Game/Mainline/TradeFrame.xml:179 | ButtonFrameTemplate | no | A | Bags.lua:1041 hooks; Supplies.lua:590 anchors a panel to it (AnchorSafe). |
| ClassTrainerFrame | Blizzard_TrainerUI/Mainline/Blizzard_TrainerUI.xml:150 | ButtonFrameTemplate (+BG, bottomInset) | yes | A | Vendor.lua:165 adds Train all. |
| AuctionHouseFrame | Blizzard_AuctionHouseUI/Shared/Blizzard_AuctionHouseFrame.xml:4 | PortraitFrameTemplate | yes | A + B (bottom tabs) | TSM owns AH for the owner: likely leave/off by default. |
| BankFrame | Blizzard_UIPanels_Game/Camelot/BankFrame.xml:59 | BankFrameTemplate (PortraitFrameTemplate, Mainline/BankFrameTemplates.xml:667) | no | A | Bags.lua parks it (:831, :994) when the bag window is on: skin only when Bags is off. |
| GuildBankFrame | Blizzard_GuildBankUI/Mainline/Blizzard_GuildBankUI.xml:165 | BasicFrameTemplate + many named art | yes | C | |
| ProfessionsFrame | Blizzard_Professions/Camelot/Blizzard_ProfessionsFrame.xml:10 | ProfessionsFrameBase = PortraitFrameTemplate + TabSystem | yes | A + B | Right side tabs (LargeSideTab). ProfessionsBookFrame does NOT load on Forever (Blizzard_ProfessionsBook.toc excludes Blizzard_ProfessionsBook.xml for camelot). InspectRecipeFrame, ProfessionsCustomerOrdersFrame: PortraitFrameTemplate(NoCloseButton), LoD. |
| LootFrame | Blizzard_UIPanels_Game/Mainline/LootFrame.xml:116 | ScrollingFlatPanelTemplate (DefaultPanelFlatTemplate) + EditModeLootFrameSystemTemplate | no | A- (no TopTileStreaks/Inset; Bg is a frame) | **Edit Mode system frame.** Loot.lua reads LootFrame.selectedSlot only. |
| GameMenuFrame | Blizzard_GameMenu/Shared/GameMenuFrame.xml:7 | MainMenuFrameTemplate (Border DialogBorderTemplate, Header) | no | B/C | Minimap.lua:140 toggles it. |
| SettingsPanel (incl. keybindings) | Blizzard_Settings_Shared/Blizzard_SettingsPanel.xml:4 | SettingsFrameTemplate (NineSlice, Bg frame, Mainline/Blizzard_SettingsPanelTemplates.xml:4) | no | A- | No KeyBindingFrame on Forever: bindings live in Settings. Options.lua:1169 hides it. Settings is taint-sensitive. |
| MacroFrame | Blizzard_MacroUI/Blizzard_MacroUI.xml:25 | ButtonFrameTemplate | yes | A | |
| AddonList | Blizzard_AddOnList/AddonList.xml:120 | ButtonFrameTemplate | no | A | |
| HelpFrame | Blizzard_HelpFrame/HelpFrame.xml:37 | DefaultPanelTemplate + Browser | no | A- | Low value. |
| InspectFrame | Blizzard_InspectUI/Camelot/Blizzard_InspectUI.xml:13 | ButtonFrameTemplate + side tabs | yes | A + B | |
| DressUpFrame | Blizzard_UIPanels_Game/Mainline/DressUpFrames.xml:272 | ButtonFrameTemplateMinimizable | no | A | Model BG textures stay. |
| TaxiFrame / FlightMapFrame | Blizzard_UIPanels_Game/Shared/TaxiFrame.xml:26 (BasicFrameTemplateWithInset); Blizzard_FlightMap/Blizzard_FlightMap.xml:5 (MapCanvas, LoD) | — | — | C | Gossip auto-opens it; leave the map canvas. |
| PetitionFrame / GuildRegistrarFrame / TabardFrame / ItemTextFrame | Blizzard_UIPanels_Game/Mainline/PetitionFrame.xml:3, GuildRegistrarFrame.xml:3, TabardFrame.xml:70, ItemTextFrame.xml:3 | ButtonFrameTemplate | no | A | ItemText Bg may be parchment (like QUEST_POPUP): check. |
| PetStableFrame | Blizzard_StableUI/Camelot/Blizzard_StableUI.xml:63 | PortraitFrameTemplate | no | A | Hunter only. |
| BarberShopFrame | Blizzard_BarbershopUI/Mainline/Blizzard_BarberShopUI.xml:10 | full-screen TopLevelParentScaleFrame | yes | leave | Not a window. |
| ItemSocketingFrame | Blizzard_ItemSocketingUI/Blizzard_ItemSocketingUI.xml:143 | ButtonFrameTemplate + named parchment/gold art | yes | A + extras | |
| ItemUpgradeFrame / ItemInteractionFrame / ScrappingMachineFrame | Blizzard_ItemUpgradeUI/Mainline/...:144; Blizzard_ItemInteractionUI/...:5; Blizzard_ScrappingMachineUI/...:45 | Portrait/ButtonFrame | yes | A | Probably dead content on Forever. |
| TransmogFrame | Blizzard_Transmog/Blizzard_Transmog.xml:4 | PortraitFrameTemplate | yes | A | Check whether transmog exists on Forever. |
| TimeManagerFrame | Blizzard_TimeManager/Mainline/Blizzard_TimeManager.xml:3 | ButtonFrameTemplate | yes | A | |
| ClickBindingFrame | Blizzard_ClickBindingUI/Blizzard_ClickBindingUI.xml:147 | PortraitFrameTemplate | yes | A | HaploBox ClickBind is its own UI. |
| EditModeManagerFrame | Blizzard_EditMode/Shared/EditModeManager.xml:4 | ResizeLayoutFrame + DialogBorderTranslucentTemplate | no | leave | UnitKit.lua:669 hooks ExitEditMode. |
| QuickKeybindFrame, ColorPickerFrame, ReportFrame, StaticPopups, ReadyCheck, RolePoll | various | dialogs | no | leave / later | Dialogs, not windows. |
| WorldMapFrame | Blizzard_WorldMap/Blizzard_WorldMap.xml:67 | WorldMapFrameTemplate, BorderFrame = PortraitFrameTemplateMinimizable (:85) | no | B (path BorderFrame.*) | WorldMap.lua moves/scales. Its quest log (QuestMapFrame) is skinned with it as one window: skinned alone it left a floating box (owner, 2026-12-11), so QuestWindows no longer touches it. |

## 2. Candidate subjects
1. **Template windows, spec only** (no helper change): FriendsFrame, ChannelFrame, RaidParentFrame, MailFrame + OpenMailFrame, MerchantFrame, TradeFrame, PetitionFrame, GuildRegistrarFrame, TabardFrame, ItemTextFrame, DressUpFrame, AddonList, PetStableFrame, BankFrame (when Bags off), PVEFrame. A shared PANEL spec moves from QuestWindows into one place.
2. **Load-on-demand template windows**: PlayerSpellsFrame, CollectionsJournal, ProfessionsFrame (+ InspectRecipe, CustomerOrders), ClassTrainerFrame, MacroFrame, InspectFrame, TimeManagerFrame, ClickBindingFrame, AuctionHouseFrame, ItemSocketing/Upgrade/Transmog. Needs a generic table {addon -> frames} on ADDON_LOADED; QuestWindows's one-off LEGACY_ADDON code should become that table (DRY).
3. **Spec variants**: LootFrame, SettingsPanel, HelpFrame (no streaks/inset: art = NineSlice, Bg); WorldMap (BorderFrame.NineSlice etc.); CharacterFrame (NineSlice only + extras).
4. **Helper extensions** (one subject each, tests in tests/test_window_skin.lua):
   - *Unnamed regions*: a spec entry that fades a parent's regions (e.g. `"LeftPaneHost:regions"`) for CharacterFrame. Must record each region's alpha the same way.
   - *Tabs*: PanelTabButtonTemplate (Left/Middle/Right + Active + Highlight, SharedUIPanelTemplates.xml:932), TabSystemButtonArtTemplate (TabSystemTemplates.xml:3), LargeSideTabButtonTemplate (:1008), MinimalTabTemplate (MinimalTab.xml:3). Need: fade the art regions, add our flat bg + selected accent, follow selection via hooksecurefunc on the owner's SetTab / TabSystem:SetTab (no SetScript), font swap on .Text.
   - *Buttons*: UIPanelButtonNoTooltipTemplate Left/Right/Middle (SecureUIPanelTemplates.xml:39); fade + our border; leave Normal/PushedTexture logic.
   - *Scrollbars*: MinimalScrollBar (Track/Thumb Begin/End/Middle, Back/Forward, Shared/Scroll/MinimalScrollBar.xml:15) and UIPanelScrollBarTemplate (SecureScrollTemplates.xml:7). Fade track pieces, tint thumb.
   - *Dropdowns*: WowStyle1DropdownTemplate Background/Arrow (Blizzard_Menu/Mainline/MenuTemplates.xml:3), WowStyle1FilterDropdownTemplate (:66).
   - *Portrait*: optional fade of PortraitContainer (keep or hide: owner decision).
   All of them must keep Apply's rules: all or nothing per element, state in our weak table, restore on switch off.
5. **Custom-art windows (later or leave)**: AchievementFrame, CalendarFrame, GuildBankFrame, LFGParentFrame (vanilla style), TaxiFrame, GuildControlUI, GameMenuFrame. Each needs its own region list.
6. **Leave alone**: BarberShop (full screen), EditModeManagerFrame, FlightMapFrame canvas, StaticPopups/secure dialogs, CommunitiesSecure dialogs, EncounterJournal (absent), ProfessionsBookFrame (absent).

## 3. Risks
- **Taint / secure layout**: UIParentPanelManager loads in the Global (secure) environment (Blizzard_UIParentPanelManager/Blizzard_UIParentPanelManager.toc) and keeps layout in frame attributes (Shared/UIParentPanelManager.lua:86-121). Apply never moves, sizes, re-parents or sets attributes, so this stays safe; any extension must keep that (no SetPoint/SetWidth on the window, no SetAttribute, no field writes). HookScript/hooksecurefunc only.
- **Protected children**: Collections spell buttons (SecureFrameTemplate), Settings (bindings, CVars), spellbook casting buttons, Communities secure dialogs: skin only the window shell, never the buttons. Apply's CreateFrame of a child under a window is non-protected; check none of the targets is protected via `frame:IsProtected()` in game (the source shows no `protected="true"` on these shells). Run Apply out of combat for LoD windows that load in combat (PlayerSpells can load on a keybind), or defer to PLAYER_REGEN_ENABLED like UnitKit.
- **Secret aspects** (12.x): Apply already refuses when AnchorSafe fails; deco frame borders re-check (WindowSkin.lua:101).
- **Edit Mode**: LootFrame is an Edit Mode system; Edit Mode re-applies layout but not art, so skinning is fine; do not anchor ours to its mover.
- **Other HaploBox parts**: BankFrame parked by Bags; TradeFrame panel (Supplies); WorldMap move/scale; PlayerSpellsFrame tabs and pages (SpellbookPages anchors at TOPRIGHT: our edge must not overlap them); Vendor Train all button on the trainer.
- **Other addons**: no ElvUI/AddOnSkins installed; EllesmereUIBlizzardSkin (concept copy) skins the same windows; if both run, double art. Detect and refuse (or document "switch the other off", as WorldMap.lua does for Leatrix Maps). Leatrix Plus may resize/move some panels.
- **Client updates**: every window name goes into tests/blizzard/contracts.json with a tag per group (like "quest-window-skin") so check.py flags renamed frames/keys; parentKey paths (Inset.Bg, TitleContainer.TitleText) are the contract. Apply's all-or-nothing makes a renamed key a silent no-skin, so contracts are the only alarm.
- **Switches**: one module "Window look" with one setting per group (character, spellbook/talents, social, group finder, merchant/mail/trade, professions/trainer, collections, system windows), default off like QuestWindows. Fold "Quest window look" in as one more group rather than a second module (DRY: one PANEL spec, one LoD table). Toggle off = restore (Apply's restore path), no reload.

## 4. Reference addons
- **EllesmereUIBlizzardSkin** (D:/repos/HaploBox/concept/EllesmereUI/EllesmereUIBlizzardSkin): custom licence, all rights reserved (index/ellesmereui/ui.md). Ideas only, no code. Worth taking: one engine + one file per window; per-window enable keys plus a master kill switch (Core/EUI_BlizzardSkin_Core.lua:24-105); state in side tables, never on Blizzard frames (ARCHITECTURE.md:45-49); a primitive per control type (WindowEngine.lua: Button :1111, Dropdown :1232, ScrollBar :1330, ScrollBarsIn :1359, CloseButton :1373, Tab :2014, TabSystem :2332, RemovePortrait :1918) which matches the extension list above; combat deferral on border refresh (:699-782).
- No MIT/permissive reference in D:/repos/HaploBox-refs/clones skins Blizzard windows (Bagnon skins only its own bags; Leatrix Plus only the minimap, index/capabilities.md:134, :530). ElvUI, Aurora and NDui are not in refs; check any licence before using one of them.

## 5. Capability discovery (2026-12-11)
Named web searches (window-skin libraries with a permissive licence; Aurora, ElvUI, NDui, AddOnSkins; 12.x reskin addons); licences read from each GitHub repository's LICENSE file and each CurseForge licence page:
- **Aurora** (github.com/Haleth/Aurora; RealUI's current release notes cover Forever, https://github.com/RealUI/RealUI/releases): all rights reserved. Reject: ideas only.
- **ElvUI** (github.com/tukui-org/ElvUI, skins module): all rights reserved. Reject: ideas only.
- **NDui** (github.com/siweia/NDui) and **AddOnSkins** (github.com/Azilroka/AddOnSkins): no licence file on GitHub; all rights reserved on CurseForge (https://www.curseforge.com/wow/addons/ndui/license, https://www.curseforge.com/wow/addons/addonskins/license). Reject: ideas only.
- **AnniversarySkins** (CurseForge): MIT, but an ElvUI plugin for TBC Anniversary that skins other addons, not the game's windows. Reject: wrong job.
- **RGX-Framework** (github.com/RGXMods/RGX-Framework): MIT, a general addon framework, not a window skinner. Reject: wrong job.
- **Scoot**, **BetterBlizzSkins** and **Forevermore Classic UI** (formerly Classic UI Restoration; supports Forever): reskin parts of the game's UI; all rights reserved (https://www.curseforge.com/wow/addons/scoot/license, https://www.curseforge.com/wow/addons/betterblizzskins/license, https://www.curseforge.com/wow/addons/forevermore-classic-ui/license). Reject: ideas only.
Result: nothing to adopt. HB.WindowSkin stays the engine; the primitives in subject 05 are our own.

## Open checks (in game)
Premade group finder style (PVEFrame or LFGParentFrame); IsProtected() on each target; ItemTextFrame Bg parchment or not; Transmog/ItemUpgrade availability on Forever.
