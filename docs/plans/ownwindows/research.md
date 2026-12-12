# Own windows: research (subject 00)

Research for the Own windows plan (roadmap P030). Done on 2026-12-12 by six read-only searches of the Forever UI source, one per window family: character, spells, collections, social, NPC and system. Each search answered the same questions for every window:
- what the player does in it;
- which game functions and events give its data;
- which actions it calls, and whether the game restricts them;
- whether the window is protected;
- what is hard to rebuild;
- what else depends on it;
- its size (S to XL);
- a recommendation.

Paths are relative to D:/repos/HaploBox-refs/clones/wow-ui-source-forever/Interface/AddOns/. Forever is game type `camelot` in the `mainline` family: a toc's `[Game]` folder is `Camelot/` and `[Family]` is `Mainline/`.

"Restricted" means `HasRestrictions = true` in Blizzard_APIDocumentationGenerated. The docs cover only `C_*` namespaces and widget methods. Legacy globals (`BuyMerchantItem`, `SendMail`, `UseInventoryItem`, ...) are undocumented, so their status is known only from how the game calls them, or from an in-game test.

## 1. Verdicts per window

| Family | Window | Size | Verdict | Why, in short |
|---|---|---|---|---|
| Character | Reputation tab | M | Replace now | Pure data (`C_Reputation`, friendship, paragon, renown); all actions free |
| Character | Skills tab | S | Replace now | `C_SkillInfo`; all actions free |
| Character | PvP rank tab | S | Replace now | Read-only (`C_MajorFactions`, season timer) |
| Character | Currency tab (TokenFrame) | M | Replace now (list) | Free list actions; the transfer (`RequestCurrencyFromAccountCharacter`, restricted) stays on the game's own CurrencyTransferMenu |
| Character | Statistics tab | S | Replace now | Read-only |
| Character | Character tab (paper doll) | L | Replace after the model and slot kits | Model scene, gear flyout, gear sets, titles, stats. Right-click use of gear is `UseInventoryItem`, reached only through a secure button (type item) |
| Character | CharacterFrame shell | S | Replace with the tabs | Its show and hide side effects must be copied: the PlayerFrame numeric text, the `CharacterFrame.Show/Hide` EventRegistry events and the micro button state |
| Character | Inspect | M | Replace after the kits | Free (`NotifyInspect`, `INSPECT_READY`), but other addons compete for `INSPECT_READY` |
| Character | Dressing room | M-L | Replace later | Needs the model kit; about 40 callers of the `DressUp*` globals |
| Character | Item socketing | S | Replace after the slot kit | `ClickSocketButton`, `AcceptSockets`: free |
| Character | Item upgrade | M | Only if Forever has upgrade NPCs | In-game check first |
| Character | Achievements | XL | Leave alone | On Forever the game sends the achievement window to Legacy Challenges |
| Spells | Trainer | S | Replace first | Plain list; buying is a click |
| Spells | Macros | S-M | Replace | Our edit box must take the text the game inserts into MacroFrameText (shift-click of a spell or item) |
| Spells | Spellbook | M | Replace | Casting needs a secure button (type spell): `CastSpellBookItem` is AllowedWhenUntainted. Picking a spell up is free (`PickupSpellBookItem`) |
| Spells | Talents | L-XL | Replace later | `C_Traits` and CommitConfig are free. SetActiveSpecGroup is AllowedWhenUntainted and needs an in-game test. Avoid the SwitchToLoadout calls |
| Spells | Click bindings | M | Keep skinned | SetProfileByInfo and ResetCurrentProfile are restricted |
| Collections | Collections shell | S | Replace | Tabs only |
| Collections | Mounts | M | Replace | All actions free; needs the model kit |
| Collections | Pets | M | Replace | All actions free; needs the model kit |
| Collections | Toys | S-M | Replace | UseToy is protected: a secure button (type toy), and its page cannot change in combat |
| Collections | Heirlooms | M | Replace later | CreateHeirloom and UpgradeHeirloom: unknown, in-game test |
| Collections | Appearances (wardrobe) | L | Replace later | Big; set and source browsing |
| Collections | Transmogrify (TransmogFrame) | XL | Keep skinned | AddNewOutfit is restricted; tied to the interaction manager |
| NPC | Gossip + quest dialog | M | Replace (one "NPC dialog" window) | `C_GossipInfo` and the quest globals are plain clicks. QuestInfo's reward edge cases are many (1419 lines) |
| NPC | Loot | S | Replace | `LootSlot` from a click; an Edit Mode system, so it needs its own position |
| NPC | Merchant | M | Replace | Plain calls. ContainerFrame.lua reads `MerchantFrame:IsShown()` and `.selectedTab` for selling, so the global stays |
| NPC | Mail | L | Replace later | Two big pages; `DropCursorMoney` restricted; bag right-click attach may need the game's SendMailFrame shown (in-game test) |
| NPC | Trade | S-M | Replace later | Money calls (`C_TradeInfo.*Money`) restricted: our own click handlers only |
| NPC | Item text (books) | S | Replace later | Plain |
| NPC | Flight master | S (list) / L (map) | Add a list beside the map; keep the map skinned | The flight map is a MapCanvas |
| NPC | Pet stable | M | Replace later (hunters only) | Model; cursor drag |
| NPC | Tabard, petition, guild registrar | S | Keep skinned | Rare; the tabard's logic lives in the TabardModel widget |
| NPC | Auction house | XL | Leave alone | TSM owns it; post, bid and buy are restricted |
| NPC | Bank | - | Done | HaploBox Bags replaces it; the BankFrame global stays (ContainerFrame.lua reads it) |
| Social | Guild bank | M | Replace | No secure parts; pairs with Bags' item buttons. Deposit by bag right-click goes through ContainerFrame.lua, which reads `GuildBankFrame` |
| Social | Guild log, guild benefits | S | Replace with a guild view | Read-only |
| Social | Friends + Quick Join | L | Replace later | The server picks FriendsFrame or SocialUIFrame at run time (`C_SocialUI.IsSystemEnabled`). The owner's client takes the SocialUI path (D004): 09 replaces that path and leaves the FriendsFrame path, with its skin, for when the game selects it. Add friend, B.net status and search are restricted |
| Social | Calendar | L | Replace later | Month view and replies first; AddEvent and UpdateEvent restricted |
| Social | Channels | M | Replace later (text only) | Voice stays with the game |
| Social | Communities / guild window | XL | Keep skinned | About 25 game files call into it; secure add and create dialogs |
| Social | Raid tab | M-L | Keep skinned | Secure unit buttons |
| Social | Group finder (vanilla LFG), Who | M | Keep skinned | Its toc is `## Secure: 1`; Search and CreateListing restricted; in-game test first |
| Social | Guild control | M | Keep skinned | Officers only |
| System | Clock (TimeManager) | S | Replace | CVars; keep the CVar names so the alarm still works |
| System | Add-on list | S | Replace | `C_AddOns`: all free |
| System | Game menu | S | Replace later | Logout, Quit and LaunchURL may only work from game code: in-game test |
| System | Inspect recipe | M | Replace later | Needs a recipe schematic widget |
| System | Quest log list (in the world map) | L | Replace later, as its own panel | Data free; the map stays |
| System | World map | XL | Keep skinned | MapCanvas and the pin ecosystem (HandyNotes, TomTom) |
| System | Settings | XL | Keep skinned | Every addon registers its options page here; opening it is restricted |
| System | Help | - | Keep skinned | The Browser widget cannot be built by addons |
| System | Professions, customer orders | XL / L | Keep skinned | Opening a profession is a spell cast; ClaimOrder and PlaceNewOrder restricted |
| System | Legacy system (reward track, challenges, legacy tree) | XL | Keep skinned | A talent tree canvas; the reward track could become a read-only view later |

## 2. Cross-cutting findings

**Opening paths.** A game window opens in one of three ways:
- a Toggle function that bindings, micro buttons and other game code call (`ToggleCharacter`, `ToggleCollectionsJournal`, `ToggleFriendsFrame`, `TimeManager_Toggle`, ...);
- a game event (`GOSSIP_SHOW`, `QUEST_DETAIL`, `LOOT_OPENED`, `TRADE_SHOW`, `SOCKET_INFO_UPDATE`, ...);
- the player interaction manager, `RegisterPlayerInteraction(type, info)`, where the last registration wins (Blizzard_UIPanels_Game/Shared/PlayerInteractionFrameManager.lua:65-66).

**Never redefine a game global.** Keybindings and secure code call `ToggleCharacter` and the others; a replaced global taints everything that runs it. The safe ways in are:
- `hooksecurefunc` on the entry point;
- `HookScript("OnShow")` on the game frame;
- our own key bindings.

**Keep the game frames alive.** Never set their globals to nil. Game code reads them:
- ContainerFrame.lua reads `MerchantFrame`, `MailFrame`, `TradeFrame`, `BankFrame`, `AuctionHouseFrame` and `GuildBankFrame`;
- tutorials read `QuestFrame`, `GossipFrame` and `MerchantFrame`;
- about 25 files call into `CommunitiesFrame` or `FriendsFrame`.

**The panel manager.** The game's windows are UIPanels (`UIPanelWindows`), laid out by UIParent in slots (left, center, doublewide). Hiding or showing a game panel from our code with `HideUIPanel`/`ShowUIPanel` can taint that layout. Our windows keep their own place (`HB.Unlock.Window`) and do not join the panel manager.

**Esc.** The game's Esc goes through `TryHandleGameMenuEsc`, which runs handlers registered with `RegisterGameMenuEscHandler` (Blizzard_GameMenuEsc.lua:76, run through `securecallfunction`). `HB.Unlock.Window` already closes on Esc; check it against this chain.

**Protected and restricted.**
- Protected parts:
  - casting a spell from the book: `CastSpellBookItem`, a secure button of type spell;
  - using gear: `UseInventoryItem`, a secure button of type item;
  - using a toy: `UseToy`, a secure button of type toy;
  - opening a profession: a spell cast;
  - the raid roster's unit buttons;
  - the secure community dialogs.
- A secure child makes its window protected: it cannot then be shown, hidden or moved in combat. Secure buttons are therefore created out of combat and kept on their own layer.
- Restricted calls must run straight from our own button's OnClick, never from a timer or an event: trade money, `DropCursorMoney`, add friend, B.net status, Who, LFG search and listing, calendar AddEvent and UpdateEvent, club sends, guild MOTD and notes.

**Unknowns that need an in-game test:**
- whether PlayerSpellsFrame can be hidden in combat (the probe in Window look gave `IsProtected()` true, false);
- SetActiveSpecGroup from addon code;
- CreateHeirloom and UpgradeHeirloom;
- Logout and Quit from addon code;
- bag right-click attaching to mail when the game's SendMailFrame is hidden;
- whether Forever has upgrade NPCs.

**Kits that several windows need:**
1. Window shell: our window, tabs, title, close, Esc, saved place. This is `HB.Unlock.Window` plus a tab strip.
2. Tree list: a scrolled list with headers that expand and collapse through the game's own calls. Used by reputation, skills, currency, statistics, add-ons, the quest log and the guild roster. `Widgets.lua` has scroll areas; Bags and TrainingTab draw their own rows.
3. Item slot button: icon, quality, count, cooldown, lock, tooltip, modified click (`HandleModifiedItemClick`), cursor pick-up and drop. Used by the paper doll, inspect, socketing, the guild bank, merchant, mail, trade and loot. Bags already has item buttons.
4. Secure action wrapper: a secure button (type spell, item or toy), made out of combat and kept on its own layer. Used by the spellbook, toys and gear use.
5. Model viewer: a ModelScene with the player actor, rotate and zoom; mount and pet actors. Used by the paper doll, inspect, the dressing room, mounts, pets and the stable.
6. Money display and money input, and a confirm dialog for click-gated actions.
7. A reward renderer shared by the quest dialog and the quest popup.

**HaploBox parts that touch these windows** (integration, by search on 2026-12-12):
- **The spellbook:**
  - SpellbookPages.lua: tabs and pages over the game's spellbook, used by TrainingTab and SpellMacros.
  - ClickBind.lua: binding mode drawn over the game's spellbook.
  - WindowLook.lua: the spells group.
  These must move to our own spellbook, or keep working while the game's book stays.
- **Gossip.lua:** auto gossip choices. These move into the NPC dialog, or keep working on the events.
- **Vendor.lua:** sell, repair and Train all. Train all must be on our trainer window.
- **Loot.lua:** faster loot and loot prompts. Must not fight our loot window.
- **Bags.lua:** item buttons and the bank. It shows the pattern: the game's frames are parked under a hidden frame (`HB.Kit.ParkBlizzard`) and hooks on the game's Toggle functions keep ours in step.
- **QuestWindows / WindowLook:** the skin of every window that is replaced is removed with it (P030).
- **Supplies.lua:** anchors to the trade window.
- **WorldMap.lua:** moves the map.

## 3. Reference addons and capability discovery (00.6, 00.7)

Searched on 2026-12-12: web search for addons that replace (not skin) the dialogue, loot, add-on list, character, pet journal and spellbook windows, then GitHub's repository search and each repository's licence through `gh api repos/<owner>/<repo>/license`. HaploBox is MIT (LICENSE). The project's choice is to keep HaploBox under MIT only:
- MIT code may be adapted, with its licence kept in Licenses/.
- MPL-2.0 and GPL code is outside that reuse scope. MPL-2.0 covers portions of files too, and a file holding covered code must be distributed under the MPL. Such addons are ideas only.

| Addon | Replaces | Licence | Use |
|---|---|---|---|
| VoltorDev/retail-style-spellbook (Forever; reviewed at revision 53f7756cabb876130f1fbcbbee051ebaa81bc760, https://github.com/VoltorDev/retail-style-spellbook/tree/53f7756cabb876130f1fbcbbee051ebaa81bc760) | The spellbook | MIT (its LICENSE at that revision) | **Adopt candidate for 03.** How it works: <ul><li>One SecureActionButton (type spell, or flyout) per spell, made in its own book (Book.lua:121, :210-222).</li><li>It opens through an override binding on the book key that clicks its toggle button (Book.lua:702); the micro button still opens the game's book.</li><li>The README intends open, close and cast to work in combat, with page, tab and search fixed. Its "Estado" section says three things are not yet verified in the client: casting in combat without "action blocked", pet autocast by right-click, and flyouts.</li></ul>Its README also says casting from the game's book gives "action blocked" once an addon changes how the book builds its tabs. It has one entry per spell with a rank chooser. Code may be adapted (MIT, licence kept). HaploBox's own in-game gate (03.6) still decides |
| HerrHaseGermany/Spellbook-Pro | Spellbook macros (highest rank) | MIT | Ideas for 03 |
| Peterodox/Narcissus | The character panel (retail) | MPL-2.0 | Ideas only (outside the MIT-only reuse scope) |
| shagu/pfUI | A whole UI for the 1.12 client | MIT | The client APIs differ; ideas only in practice |
| s0h2x/Immersion-WotLK | The gossip and quest dialog | MIT in the fork; the original Immersion's licence not found | Ideas only (unclear provenance) |
| Dialogue UI (Peterodox; source https://github.com/Peterodox/YUI-Dialogue) | The gossip and quest dialog | All Rights Reserved (https://www.curseforge.com/wow/addons/dialogueui) | Ideas only |
| Xuerian/XLoot | The loot window | All rights reserved (its LICENSE) | Ideas only |
| Cryzer/QUI | A UI suite | GPL-3.0 | Ideas only (outside the MIT-only reuse scope) |
| Rematch (Gello) | The pet journal | All Rights Reserved (https://www.curseforge.com/wow/addons/rematch) | Ideas only |

No library for replacing game windows in general was found. The kits stay HaploBox's own.

## 4. Owner direction (2026-12-12)

- Every game window is replaced in the end, not only skinned.
- The game's art (parchment, talent tree pictures) may go; HaploBox art may come later.
- Until a window is replaced its Window look skin stays.

The windows the owner named after the Window look check are:
- spellbook and talents;
- appearances (collections);
- character, with reputation and skills.
