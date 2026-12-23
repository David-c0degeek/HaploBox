> Study notes of 2026-12-23, read from source at DaylightUI 3.0.4 (75b146e8) and HaploBox df8bada. Nothing here was run or checked in the game; lines marked UNVERIFIED were inferred. Techniques are described in our own words; DaylightUI is all rights reserved and none of its code, art or layouts is reproduced.

# Inventory, economy and text surfaces: DaylightUI 3.0.4 (THEIRS) against HaploBox (OURS)

Read-only study, 2026-12-23. All techniques are described in my own words; only file:line and identifiers are cited. Nothing was run, nothing was written in either repository.

Paths: THEIRS relative to D:/repos/DaylightUI, OURS relative to the HaploBox tree, client source (CLIENT) relative to D:/repos/HaploBox-refs/clones/wow-ui-source-forever/Interface/AddOns.

How it was read: OURS by me (headers, outlines, the carrying functions of all 17 files). THEIRS by five parallel readers, one per module, whose detailed notes (40 to 53 KB each, every claim with file:line, reading depth stated at the top of each) are beside this file:
- study notes: parts/bags.md
- study notes: parts/auctionhouse.md
- study notes: parts/chat.md
- study notes: parts/tooltip.md
- study notes: parts/mail-and-craft.md

Confidence: THEIRS claims come from those readers; I spot-checked the ones that drive a recommendation against the client source (marked CHECKED). Parts the readers only outlined are listed in their files; anything not confirmed is marked UNVERIFIED here. The layout and paint code of the three auction pages, six Rich tooltip files and about half of the chat view files were read as outlines only.

Size: THEIRS about 55,000 lines in this area (Bags 13.2k, AuctionHouse 11.2k, Chat 10.9k, Tooltip 10.7k + Tips 0.5k, Mail 3.2k, Craft 5.3k, ItemStats 117, Alts 168) and about 47,000 lines of tests for it. OURS 5,718 lines in 17 files and about 6,650 lines of tests in 14 files.

---

## 1. Inventory: what THEIRS does

### 1.1 Bags (DaylightUI_Bags/)
- One combined bag window in place of the game's; three views (grouped shelf, bag grid, sortable list). Defaults.lua:6,34; Window.lua:119-125,1851-1890.
- Slot decorations: quality ring, grey dim, red tint on unusable items, bind text, item level, set mark, junk coin, cheapest-junk dot, new-item dot, finished-quest-item mark, padlock, kept-slot underline, own cooldown text. Items.lua:853-899,1095-1403; QuestNeed.lua:102-150; Junk.lua:78-103.
- 19 built-in categories plus custom ones by search expression or pinning; rename, colour, reorder, fold; a Recent group; export and import; import of another bag addon's categories. Categories.lua:31-59,183-405,407-703,742-758.
- Stacks of one item shown as one tile; partial stacks merged on open; Clean Up by the game's sort, own sort planner when slots are kept or junk is hand-marked. Layout.lua:381-402,536-555; Stack.lua:102-119; Keep.lua:454-523; Window.lua:1085-1097.
- Vendor: auto-sell the Junk group, hand-mark junk, lock items against sale, auto repair with guild funds first, warlock shard delete one per click. Junk.lua:105-181,208-261; Guard.lua; Repair.lua:30-56.
- Move everything the search matches to trade, mail, vendor or bank with one button. Move.lua:25-126.
- Search language: substring, keywords, negation, and/or, quality and item-level comparisons, the client's localised type names. Search.lua:122-147,211-351.
- Bank window on the same code (character and account tabs, buy tab, deposit, gold in/out); offline viewer of other characters; tooltip item counts per character, bank, account bank and total. Bank.lua:1-12; Viewer.lua:1-10; Saved.lua:306-369.
- Tool row spells (Disenchant, Pick Lock, Feed Pet) through a hover-placed secure overlay. Disenchant.lua:1-19,175-205.
- Controller key map, third-party corner marks, plugin groups. Window.lua:470-749; Plugins.lua:172-356.

### 1.2 Auction house (DaylightUI_AuctionHouse/)
- Own three-tab window (Buy, Sell, My auctions) over the parked game frame, swappable back at run time. Window.lua:33-41,421-444,504-549.
- On-demand full scan through C_AuctionHouse.ReplicateItems with a progress band and a persisted 15 minute cooldown. Scan.lua:173-213; Replicate.lua:307-334.
- Buy: category tree, recent and favourite searches, filters, percent of usual price, two-click commodity purchase, safety ask above 1.5 times usual. BuyPage.lua:54-405,1581-1773; Buy.lua:58-64,122-210.
- Sell: bag items grouped and price-checked in the background, auto price (match own and alt listings, undercut others by 0 by default), deposit and net, warnings below vendor value and below a depth floor, Sell all. SellPage.lua:202-288,588-620,832-843; Options.lua:17-23.
- My auctions: status per row (undercut, lowest, sold, has bid), one-click cancel with a cost ask, bids list. AuctionsPage.lua:134-195,470-501.
- Price memory per ruleset: 14 daily lows per item plus last-seen price, time and quantity; usual price as an age-weighted median; items unseen for keepDays = 60 dropped at login. Store.lua:1-10,229-283; Market.lua:30-88.
- Tooltip lines: auction price, usual price, age, whole stack (Shift for one), disenchant value, crate contents, recipe reagent cost. Tooltip.lua:104-143,168-250,292-365.
- Vendor buy prices learned at merchants. Vendor.lua:20-54.
- A public price table for other modules (DaylightUI.AuctionPrices). Bridge.lua:22-119.
- ItemStats.lua (core, 117 lines): English patterns for the green Equip sentences with a short form and stat keys; read by the tooltip shortener and inspect totals, not by the auction module. ItemStats.lua:19-117.
- Alts.lua (core, 168 lines): per character only a ruleset kind and a forgotten flag; lists and forgets alts; decides which alts are reachable (same ruleset). Other modules write the money, inventory and mail name it reads. Alts.lua:40-168.

### 1.3 Chat (DaylightUI_Chat/)
- Two styles: an own message frame and tab row over the parked game windows (default), or the game windows restyled. Box.lua:1-26,1301-1340; Chat.lua:1-33,402-429; setting style.
- Tabs as sets of message kinds with an editor, unread counters, a second panel elsewhere on screen. Kinds.lua:549-565; Tabs.lua:168-298; Box.lua:1611-1727.
- Hide rules: never, in fights, fights plus idle fade, or always with floating lines. Chat.lua:942-1301.
- Line decoration: short channel tags, timestamp tint, level before the name from a session cache, mention highlight and sound, class colours through the game's own setting only. Tags.lua:355-468; Levels.lua:1-159; Extras.lua:249-328; Chat.lua:1419.
- URLs clickable into a copy box; link tooltips on hover. Links.lua:1-95; LinkTips.lua:1-146.
- Spam: same-sender repeats, advert patterns, word list, kept aside under one note. Extras.lua:163-246; Box.lua:283-349.
- Whispers: own sound, conversations per person with tiles, card and hub window, away reply. Whisper.lua; Talk.lua; Tiles.lua; Convo.lua; Thread.lua; Hub.lua.
- Edit box: up/down recall of 50 sent lines, edge in the channel colour. Recall.lua:1-157; Feel.lua:178-225.
- History across reload and optionally logout (100 lines); copy window (300 lines). History.lua:71-135; Copy.lua:28-139.
- Chat bubbles redrawn by overlay frames outside instances. Bubbles.lua.

### 1.4 Tooltip (DaylightUI_Tooltip/ and core Tips.lua)
- Three styles: simple, very simple, and a Rich card drawn over the game tooltip (default). Defaults.lua:20; Rich/*.
- Fonts, sizes, scale, own border; fade in and a ghost fade out. Tooltip.lua:503-526,2175-2195; Ghost.lua.
- Placement at an own mover handle or at the cursor with offsets; side flip when the tooltip and its compare tooltips overflow. Tooltip.lua:1953-1979,2051-2063.
- Unit tooltips: class or reaction colour on name and border, restyled health bar, guild rank, target-of line, zone of a group member, buffs, hide in combat unless Shift, no tooltip on the fishing bobber. Tooltip.lua:705-911.
- Item tooltips: quality border, short stat sentences (English), item level, stack size, item and spell IDs, vendor row with coin icons, per-item price with Shift, a vendor price for quest rewards, suppress auto compare. Tooltip.lua:962-1565.
- Spell tooltips recoloured by meaning. Tooltip.lua:1618-1686; Tips.lua:284-365.
- Plugin lines and adapters for other addons' rows. Tooltip.lua:1727-1794; Rich/Foreign.lua:446-547.

### 1.5 Mail (Mail/)
- Own three-tab window (Inbox, Send, Ledger) over the parked MailFrame; steps aside when a known mail addon is loaded. Window.lua:296-353; Module.lua:28-43.
- Inbox: rows with days left, auction letters shortened to item and outcome, search and four filters, per-letter actions with a timed second click for COD and non-empty deletes. Inbox.lua:220-251,303-332,601-712.
- Collect all, collect ticked, collect sold only (Shift). Inbox.lua:757-856,909-924.
- Send: up to 12 attachments in one letter, recipient chips from recent names, own alts and the client's completion, auto subject. Send.lua:54-82,120-263,468-570.
- Ledger: gold in and out by 8 kinds per day, top items, last entries. Ledger.lua:31-39,194-272; LedgerPage.lua:191-240.
- No bulk send to alts and no splitting over several letters (the reader checked: Send.lua:46-82 is name suggestions only).

### 1.6 Professions (Craft/)
- Own two-pane window over the parked ProfessionsFrame, one tab per profession, a read-only view for linked recipes. Window.lua:942-1031; View.lua.
- Recipe list from the live C_TradeSkillUI (learned recipes only), categories, favourites, search by name, material or item level, chips. Data.lua:48-57,511-554; List.lua:114-150.
- Create, amount, Create all with a progress row and Stop; enchant target memory. Make.lua:85-174,225-330.
- Skill-up chance per row and a range bar (off by default) from a static table of yellow and grey thresholds. SkillUps.lua:1-5; Data.lua:187-235.
- Cost, sale, cut and profit from a price source (own auction module or another auction addon). Profit.lua:29-100,151-238.
- Tracked recipes panel; professions key. Track.lua:221-290; Key.lua:41-98.
- No crafting queue (the reader checked: Make.lua:225-238 runs one recipe N times in one client call).

---

## 2. How THEIRS does it

### 2.1 One pattern everywhere: park the game frame, show an own window
- Bags: the game's ContainerFrames are re-parented to a hidden frame; post-hooks on the ten global open/close/toggle functions lead to one coalesced check a frame that shows or hides the own window by IsAnyBagOpen. DaylightUI_Bags/OpenClose.lua:19-46,147-170,272-297.
- AuctionHouseFrame, MailFrame, ProfessionsFrame: kept truly shown under a 1x1 holder at alpha 0, scale 0.001, mouse off, because their own OnHide ends the server session. Windows/Follow.lua:1-50. The follower polls the parked frame's shown state from an OnUpdate (Windows/Follow.lua:403,440); whether that poll runs while nothing is open is UNVERIFIED.
- Closing uses a plain Hide on the game frame, never HideUIPanel and never the game's close functions, after a blocked-action bug traced to the panel manager. Windows/Follow.lua:180-192; CHANGELOG.md:342.
- Chat: game chat frames stay alive at alpha 0 with mouse off in the default style and keep typing, sending and the reply target. DaylightUI_Chat/Box.lua:616-645.
- Tooltip: GameTooltip stays the live frame; its art and, in Rich, its lines are set to alpha 0 and an own card is a child of it. DaylightUI_Tooltip/Tooltip.lua:143-146; Rich/Panel.lua:209-258,1453-1538.

### 2.2 Secure frames and taint avoidance
- Bag slots are the game's ContainerFrameItemButtonTemplate under a plain holder frame whose ID is the bag; the button's SetBagID is not called. Created out of combat only, grow-only pool. DaylightUI_Bags/Items.lua:5-7,17; Bags.lua:101-135. CHECKED: the template's GetBagID falls back to the parent's ID (CLIENT Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua:1845-1847).
- The fill skips three template methods (SetHasItem, SetReadable, UpdateCooldown) because they write Lua fields the game's controller code reads later; their effect is redone by own code. DaylightUI_Bags/Items.lua:1574-1611. CHECKED: hasItem is read only in the gamepad helpers (CLIENT ContainerFrame.lua:3159,3199,3221,3241), not in the mouse click path (1503-1611).
- Never called from addon code: CloseAllBags, OpenAllBags, the bag-open EventRegistry events, the bank panel's type setter. OpenClose.lua:48-53,172-200; Bank.lua:120-124.
- Bank tab purchase through the game's purchase button template. Bank.lua:170-175,268; CHANGELOG.md:2765.
- Locked items are guarded by unregistering clicks and drags on the slot while a vendor is open, not by wrapping the click. Guard.lua:23-37.
- Protected actions inside own windows (Disenchant on a slot, Stop crafting, profession tabs): one secure button on UIParent placed by coordinates over the hovered control, out of combat, hidden at combat start. Windows/Cast.lua:1-31,101-180.
- Auction purchases, posts and cancels: no secure frames; the client call is made directly and synchronously inside the click or key handler, never queued. AH.lua:306-333; Buy.lua:130-146; Post.lua:244-280. Background price checks pause for 4 s after any input so a click is not refused as busy. SellPage.lua:55-56,454-461.
- Crafting: C_TradeSkillUI.CraftRecipe straight from OnClick, and before the pressed button is hidden (else the client blocks it). Craft/Make.lua:225-238; CHANGELOG.md:2247.
- Chat: no Lua field written on chat frames or edit boxes (side tables keyed by frame); on edit boxes only OnKeyDown is hooked; sent lines come from the EventRegistry pre-send callback; no send button, because sending from addon code taints the line. Chat.lua:25-33,637-643; Recall.lua:4-6,141-154; Box.lua:1477-1480.
- Chat links whose click must be the game's (player names, profession links, invites): an invisible frame from the game's own hyperlink template is laid over each visible line with a link. Links.lua:145-163,252-310. About 170 lines that exist only because their own message frame replaces the game's.
- Tooltips: lines only through TooltipDataProcessor post-calls behind one helper that also skips other addons' hidden scanner tooltips. Tips.lua:378-409. Rules: never Hide and never SetOwner the game tooltip from addon code; call Show only when it is already shown. Tooltip.lua:127-159,1862-1867,836.
- The no-method-hook rule (CONTRIBUTING.md:60-62) has reviewed exceptions: a read-only AddMessage post-hook for the own chat box (Box.lua:561-568) and Show/SetShown/SetAlpha post-hooks on the tooltip in Rich style (Rich/Rich.lua:139-153; tests/guards_allow.lua:23-32,92).

### 2.3 Secret values
- One predicate (DUI.IsSecret, Core.lua:564-566); every value that is compared, used in arithmetic or as a key is checked first. A secret may only go into a widget setter.
- Chat: a secret line is shown as it is and never shaped, filtered, deduplicated by text or saved. Box.lua:475-478; History.lua:54. Reads that can come back secret in a dungeon are handled one by one: the edit box's font and focus, GetNumPoints, alpha. Chat.lua:112-160,628-635,1056-1072.
- Tooltip: health is never read (UnitHealth goes straight into a StatusBar, percent into SetFormattedText); a secret unit token falls back to the owner frame's unit, then mouseover; GetPoint results are read under pcall; a pooled font string that once showed a secret is reset before reuse. Rich/Panel.lua:365-379,416-429; Rich/Read.lua:156-204; Tooltip.lua:2007-2018; Style.lua:4643-4655.
- Bags and auction house: container info is used as plain values (the bags reader marks this assumption UNVERIFIED); the auction module wraps money, GUIDs, error codes and tooltip fields in a helper that returns nil for a secret. AH/Items.lua:125-128; Buy.lua:72-77.
- Mail inbox fields are not checked at all. Mail/Inbox.lua:55-60.

### 2.4 Combat lockdown
- DUI.AfterCombat(fn, key): run now or at PLAYER_REGEN_ENABLED; a repeat with the same key replaces the queued one. Core.lua:776-794. DUI.AfterRestrictions for client restrictions. Core.lua:814-830.
- Bags: module build, pool resync, relayout of protected buttons and saves are deferred; sort, stack, sell, repair and bag swaps are refused in combat. Window.lua:1086,1385-1387,1527-1539,1861.
- Parked game frames are handed back at combat start where a protected frame would otherwise make the own window protected. Craft/Window.lua:508-515; AH/Window.lua:486-489.

### 2.5 Idle cost and throttling
- CONTRIBUTING.md:90 and tests/test_lag.lua: nothing per frame while idle, counted by a test.
- Bags: BAG_UPDATE only records the bag, BAG_UPDATE_DELAYED acts once; dirty flags per bag; a closed window only marks; a self-hiding worker pre-fills at about 2 ms a frame while closed. Window.lua:1452-1476,1695-1702; Prep.lua:49-127.
- Scripted item moves are paced: 0.15 s per sale or stack merge with a link and lock re-check, 0.2 s sort rounds. Junk.lua:208-244; Stack.lua:13-16; Keep.lua:20-21.
- Auction house: one request in flight, at most 100 searches in 61 s, scan rows read in slices of 250 rows or 6 ms. AH.lua:66-68,125-137; Items.lua:9-20. No OnUpdate in the module.
- Chat: one OnUpdate watcher that runs every frame and does real work every 0.25 s (re-anchor, re-park, tabs), setting only what differs. Chat.lua:782-801,1472-1483. This is permanent polling.
- Tooltip: a driver frame shown only while the tooltip is shown; re-anchor only when the point moved; text-keyed memos capped at 256. Tooltip.lua:52-81,2521-2528,2630-2636.
- Mail: Collect all is a timer chain at 0.15 s that waits on C_Mail.IsCommandPending. Inbox.lua:805-829.

### 2.6 Settings, defaults and options
- Per module: a Defaults.lua table and an Options.lua data table of pages, groups and rows (type, key as a dotted path, label, desc, min/max/step, values, hidden and disabled predicates). CONTRIBUTING.md:82-88; AH/Options.lua:49-130. The options window draws and searches them.
- Settings are per profile; per-character and account data go through DB.Character() and DB.Root() in one SavedVariable; the auction module has its own account-wide SavedVariable keyed by ruleset. Base.lua:33-59.
- A setting change calls one Refresh per module that re-applies everything. Bags Window.lua:1892-1908.

---

## 3. OURS: the equivalent and how it differs

| Area | OURS | Difference |
|---|---|---|
| Bag and bank window | Bags.lua (1262). Game template slots (Bags.lua:261-287), game bag frames parked (1212), open/close followed by post-hooks with one sync a frame (915-959, 1214-1227), offline view from Item data with plain buttons (295-316, 343-369), three layouts incl. 9 fixed categories (375-433), substring search (182-191), the game's own sort (655-682), bag bar (1034-1130) | Same core design as THEIRS, arrived at independently, in a tenth of the code. No custom categories, no search language, no stack combining, no own sort, no easing |
| Slot paint | drawBagSlot calls the template's own update methods incl. SetHasItem, UpdateCooldown, SetReadable (Bags.lua:97-117) and SetBagID (282) | THEIRS skips those three and SetBagID on purpose (2.2) |
| Bag refresh | 13 events to one next-frame redraw of the shown windows (Bags.lua:993-1000, 1239-1246); a hidden window returns at once (485) | THEIRS keeps dirty flags per bag and pre-fills; ours redraws all shown slots, which is simple and only costs while a window is open |
| Item data | Items.lua (488): bags, bank, account bank, equipped, money, mail, auctions, currencies in HaploBoxItems; a 0.2 s burst timer per kind, deferred in combat (437-456); every field secret-checked | THEIRS saves bags, bank and money only (Saved.lua:119-126), no mail or auctions |
| Team sync | ItemSync.lua (381): digest, request, answer in pieces over addon whispers between accounts | THEIRS has nothing like it |
| Tooltip counts, search | ItemOwners.lua (203): owner lines through a post-call (48-69), calls tip:Show() at 68; a search window over every known item (84-100) | THEIRS never calls Show from an adder (Saved.lua:363-368); has per-line switches; no cross-character search window |
| Delete cheapest | Cheapest.lua (292): a window with guarded deletes, opens on a full bag | THEIRS marks the cheapest grey with a dot (Junk.lua:78-103) and has no delete flow except shards |
| Vendor | Vendor.lua (189): sells greys one per 0.2 s with slot re-check (74-95), keep list of IDs, repair with guild funds first (97-116), Shift skips, auto summon, Train all | THEIRS sells its Junk group, which leaves out equipment-set and quest greys (Categories.lua:63-67), and re-checks the guild repair after 0.5 s (Repair.lua:44-55) |
| Supplies | Supplies.lua (706): team water, food and healthstone counts, conjurer's trade panel with secure conjure buttons | Missing in THEIRS |
| Chat | Chat.lua (477): skins the game's frames, parks the buttons, no fade, not sticky, arrows, edit box on top, copy window, 256 lines kept across /reload only (413-432). Writes no field and sets no script on game chat frames (header 1-12) | THEIRS restyle mode is the same idea; its default own chat box is 3,260 lines more. We lack URL links, mention alert, short tags, sent-line recall, hide in combat |
| Whispers | Whispers.lua (199): followers forward whispers to the leader, who answers through them | Multibox feature, missing in THEIRS. THEIRS has conversation windows, missing in ours |
| Tooltips | Tooltips.lua (159): background, edge, font, class-coloured names; post-hooks and post-calls only (136-158) | THEIRS adds placement, IDs, item level, target-of, guild rank, hide in combat, health bar style and the Rich card |
| Mail | Skins/Mail.lua (76): skin only. Items.lua reads the inbox for item data (282-302) | THEIRS replaces the window and adds collect, send helpers and a ledger. The game's own Open All button stays in ours |
| Auction house | Skins/AuctionHouse.lua (29): skin only. Items.lua records owned auctions (305-330) | THEIRS: full window, scan, price history, tooltip prices |
| Professions | Skins/Professions.lua (117) skin; ProfessionRecords.lua (159) keeps what the window showed (colour, grey level, points); ProfessionGuide.lua (384) works out a path to 300; ProfessionRecipes.lua (275) data | THEIRS replaces the window and has skill-up chance and profit; it has no levelling path |
| Loot | Loot.lua (322): team free-for-all rule, faster auto loot, bind confirmations | Not in THEIRS' area (their loot feed is in another module) |
| Settings | Each module declares defaults and option rows in its NewModule call (for example Bags.lua:26-61); HB.SetOption checks and redraws once | THEIRS splits Defaults.lua and Options.lua per module; ours is one table per module, shorter |
| Game touch points | Every hook or game frame use carries a blizzard: tag checked against the client source (docs/code-rules.md, Blizzard touch points) | THEIRS has a guard test with an allow list but no pin of the client source per touch point |

---

## 4. Verdict table

| Feature | Verdict | Reason and evidence |
|---|---|---|
| Bag slots that stay usable (taint) | equal design; theirs more hardened | Both use the game template under a holder with the bag as ID and never call the game's open/close. THEIRS also avoids SetHasItem/SetReadable/UpdateCooldown (Items.lua:1574-1611); ours calls them (Bags.lua:105,115,116). Matters for controller users only (CLIENT ContainerFrame.lua:3159-3241) |
| Following the game's bag open/close | equal | THEIRS OpenClose.lua:147-170; OURS Bags.lua:915-959. Both one check a frame |
| Closing the bags with the own X | theirs better | THEIRS hides the game's parked frames directly so the game no longer counts them open (OpenClose.lua:172-188, 318-325). OURS leaves them counted open, so the next Esc can be spent on them (roundoff 01-bugs.md, slice 2) |
| Bag layout, categories, search | theirs better, far heavier | 19 + custom groups, search language (Categories.lua, Search.lua: 1,600 lines) against 9 fixed groups and substring (Bags.lua:182-191,375-433) |
| Stack merge, own sort, kept slots | missing in ours | Stack.lua, Keep.lua. Ours uses the game's sort only (Bags.lua:655-682) |
| Idle cost of the bag window | equal | Both do nothing while closed except THEIRS' pre-fill worker (Prep.lua) |
| Offline view and saved inventories | ours better | Ours also saves mail, auctions, equipped and currencies and syncs across accounts (Items.lua:204-362, ItemSync.lua). THEIRS: bags, bank, money (Saved.lua:119-126) |
| Tooltip item counts | equal; theirs has switches and no Show | Saved.lua:306-369 against ItemOwners.lua:48-69 |
| Item search across characters | missing in theirs | ItemOwners.lua:84-202 |
| Sell junk | theirs slightly better | Both paced with a slot re-check. THEIRS never sells set or quest greys and allows hand-marked junk (Categories.lua:63-67, 770-802). OURS has a keep list of IDs and Shift to skip (Vendor.lua:30-36,118-127) |
| Auto repair | theirs slightly better | Re-check after a guild repair that was short and pay the rest from own gold (Repair.lua:44-55; CHANGELOG.md:2881). OURS decides once (Vendor.lua:97-116) |
| Delete cheapest when full | ours better | Cheapest.lua with guarded deletes; THEIRS only marks the cheapest grey |
| Team supplies and conjure trade | missing in theirs | Supplies.lua |
| Chat look on the game's frames | equal | THEIRS classic style (Chat.lua:402-429) and OURS Chat.lua do the same thing |
| Own chat box, tabs by kind, second panel | missing in ours, not wanted | 3,260 lines and a taint workaround layer (Links.lua:145-310). Roadmap decision P025 keeps the game's chat frames |
| URL links, mention alert, sent-line recall, short tags | missing in ours | Links.lua:24-95; Extras.lua:249-328; Recall.lua; Tags.lua |
| Chat history | equal | Both save at logout and restore by AddMessage, skipping secret and Battle.net lines (History.lua:61-133; Chat.lua:413-432). THEIRS can also restore after a logout |
| Copy chat | equal | Copy.lua:28-139; Chat.lua:330-411 (ours has search) |
| Chat idle cost | ours better | Ours is event-driven (Chat.lua:459-476). THEIRS polls every 0.25 s for ever (Chat.lua:1472-1483) |
| Whisper forwarding to a leader | missing in theirs | Whispers.lua |
| Whisper conversation windows | missing in ours | Talk, Tiles, Convo, Thread, Hub: 1,950 lines |
| Tooltip look | equal | Both restyle after the game with post-calls and script hooks |
| Tooltip placement at cursor or handle | missing in ours | Tooltip.lua:1870-1945,2007-2018 |
| Tooltip extras (IDs, item level, target-of, guild rank, hide in combat) | missing in ours | Tooltip.lua:705-859,1017-1036,1546-1565 |
| Rich tooltip card | missing in ours, not wanted | 7,000 lines, four refill skip paths, three method hooks against their own rule (tooltip notes, 2.6 and 4.1) |
| Mail window, collect, ledger | missing in ours | Mail/*: 3,178 lines. The game's Open All stays available in ours (Skins/Mail.lua:6) |
| Auction prices, scan, own window | missing in ours | DaylightUI_AuctionHouse: 11,164 lines |
| Profession window | missing in ours, not wanted | Craft/Window, List, Recipe, Make: 3,000 lines re-implementing the game's window |
| Skill-up chance | theirs better | Yellow and grey thresholds with a self-check against the client's colour (Data.lua:187-229). OURS counts one point a craft up to the grey level (ProfessionGuide.lua:186) |
| Levelling path to 300 | missing in theirs | ProfessionGuide.lua |
| Crafting profit | missing in ours | Craft/Profit.lua; needs price data we do not have |
| Options declaration | equal | Both declarative. Ours keeps defaults and rows in one place per module |
| Traceability to the client source | ours better | blizzard: tags, contracts and pins (docs/code-rules.md) against an allow list (tests/guards_allow.lua) |
| Tests | theirs broader, ours proportionate | 47k lines against 6.6k; THEIRS models hardware events, throttles and secret-tainted widgets in the fake client (section 8) |

---

## 5. Ideas worth adopting, ranked by value against effort

Each is a behaviour to rebuild in our own way. None needs their code.

1. **Do not call the template's SetHasItem, SetReadable and UpdateCooldown when painting a bag slot.** They write fields (hasItem, readable) from addon code; the game's controller helpers read hasItem before using an item (CLIENT ContainerFrame.lua:3159-3241). THEIRS traced a controller blocked until reload to exactly this (CHANGELOG.md:1141,1175,1487,2841). Lands in Bags.lua drawBagSlot (97-117): drop three calls, set the cooldown with the game's cooldown helper instead. Removes code. Value: closes a taint path before the owner or anyone uses a gamepad; for mouse play the click path does not read those fields, so this does not explain roadmap R029. Effort: small, with a test that the fields stay unwritten.
2. **Stop calling tip:Show() inside the item post-call.** The game shows the tooltip after all post-calls; THEIRS found a Show from an adder drew twice and that Show on a not-yet-shown tooltip runs the game's show handlers from addon code (DaylightUI_Bags/Saved.lua:363-368; tooltip notes 2.2). Lands in ItemOwners.lua:68: delete the line, or keep it only when the tooltip is already shown. Removes a line. UNVERIFIED in game whether the owner lines still size the tooltip right without it on every path (bag slot, chat link, compare); test_itemowners.lua should cover a late add.
3. **On the own X, hide the game's parked bag frames directly.** That makes the game stop counting its bags as open, so Esc is not swallowed, without calling CloseAllBags (THEIRS OpenClose.lua:172-188, 318-325; their Esc-menu follow-up at CHANGELOG.md:236 and OpenClose.lua:232-249). Lands in Bags.lua bagsHidden (970-974). Adds a few lines. UNVERIFIED whether a plain Hide of a ContainerFrame from addon code leaves the taint that 01.4 removed; it must be checked with the bank test of manual-actions 01.3 before it ships. Do not do it if that check fails.
4. **Never sell a grey that is in an equipment set or is a quest item.** THEIRS made this a hard rule after a report (CHANGELOG.md:2881; Categories.lua:63-67). Lands in Vendor.lua sellable (30-36), reusing the two container calls Bags.lua already makes (GetContainerItemEquipmentSetInfo at 219, GetContainerItemQuestInfo at 100). About four lines.
5. **Guild repair: look again half a second later and pay the rest from own gold.** Lands in Vendor.lua repair (97-116). About six lines. THEIRS: Repair.lua:44-55.
6. **A skill-up estimate that is better than one point a craft.** THEIRS uses chance = (grey - skill) / (grey - yellow), 1 while orange, and shows it only when the table's colour for the current skill equals the colour the client reports (Craft/Data.lua:187-229). We already record the grey level and the colour per seen recipe (ProfessionRecords.lua:45-55). The yellow threshold is missing. Rebuild: take yellow from the client's own skill ability data with tools/profession_recipes.py (a client fact, allowed by the plan's rule 6; their table itself must not be copied), or learn it from our records when a recipe's colour changes. Lands in ProfessionGuide.lua crafting (186) and the data tool. Makes the "about N" counts honest; adds a column of data. Medium effort.
7. **A stand-alone tooltip placement option (cursor or a HaploBox unlock element)** by the technique in 2.2: a post-hook on the global GameTooltip_SetDefaultAnchor that only sets a flag, then re-anchor from the tooltip's own update, only when the point changed, never SetOwner. THEIRS Tooltip.lua:1870-1945,2007-2018; CLIENT Blizzard_SharedXML/SharedTooltipTemplates.lua:87-94. Lands in Tooltips.lua with a switch. About 60 lines. Only if the owner wants it: nothing in the plan asks for it.
8. **Hide unit tooltips in combat unless Shift, item and spell IDs, item level line.** Each is a post-call of 10 to 30 lines in Tooltips.lua behind its own switch (THEIRS Tooltip.lua:705-707,1017-1036,1546-1565,1888-1898). The hide must be alpha 0, never Hide (their lesson, section 7). Only on request.
9. **Clickable URLs in chat.** A message filter that wraps a URL in the game's addon link type only when a cheap substring test hits, and a copy box on click through the EventRegistry SetItemRef callback we already use (Whispers.lua:197). THEIRS Links.lua:24-95,320-339. Lands in Chat.lua, about 50 lines, one switch. Fits decision P025 (the game's frames keep doing the work).
10. **Sent-line recall with plain Up and Down** from the pre-send EventRegistry callback and an OnKeyDown script hook, never storing secure slash commands. THEIRS Recall.lua. We already switch Alt-arrow mode off (Chat.lua:286-297), so the game's own Up/Down history may already do this; check in game before building anything. Likely nothing to build.
11. **Vendor buy prices learned at merchants, and a price API seam.** Only if profit or auction prices are ever wanted. THEIRS Vendor.lua:20-54 is 35 lines. Not now (YAGNI).
12. **Test-world ideas** (section 8): a hardware-event counter in the stubs so a protected call outside a click fails the test, and widget stubs that mark a field as written by addon code. Lands in tests/stubs.lua. Would have caught the Buy slot bug of 01.12 before the game did.

Not worth adopting (their way is heavier than we need):
- The own bag layout engine with easing, shelf packing, combined stacks and an own sort planner (Layout.lua 1,813, Keep.lua 523). The game's sort and our three layouts cover the owner's use.
- The own chat box with tabs by kind and the link-twin layer. Our chat stays the game's, which makes their whole taint class impossible.
- The Rich tooltip card. 7,000 lines to re-draw what the game already drew.
- Own mail, auction and profession windows. Each re-implements a game window and then needs a swap button back to it. If the owner wants one feature from them (collect all with a bags-full check, a price line), build that feature on the game's window.
- The auction request line with answer attribution (AH.lua:411-435): it exists only because their parked game frame sends its own queries.
- The permanent 0.25 s chat watcher.
- The bag search language. If more than substring is ever wanted, quality and item-level terms are the two worth having.

---

## 6. What HaploBox does better or has that they lack (keep)

- Team features: item data shared across accounts (ItemSync.lua), whisper forwarding (Whispers.lua), team supplies and the conjure trade panel (Supplies.lua), team loot rule (Loot.lua). Nothing comparable in THEIRS.
- Richer item data: mail, owned auctions, equipped, currencies besides bags and bank (Items.lua:204-362), all secret-checked on read (for example 134-150). THEIRS assumes container info is plain.
- Item search across every known character (ItemOwners.lua:84-202) and the delete-cheapest window with its safety checks (Cheapest.lua:1-13).
- A profession path to 300 (ProfessionGuide.lua) on top of records of what the game showed (ProfessionRecords.lua). THEIRS has chance numbers but no path.
- Chat without polling and without own display engine; the comment at Chat.lua:1-12 states the same no-field, no-script rule THEIRS reached after several taint bugs.
- The bag probe and the 01.4 fix already encode the lesson THEIRS paid for over four releases: never call the game's bag open/close from addon code (Bags.lua:14-18).
- Every game touch point is tagged and pinned against the client source, so a patch reports what changed. THEIRS relies on guessed contracts in several places and says so in comments (auction notes 3, heavy parts).
- One table per module for defaults and options; every module off by default and switchable.
- Size: the same bag-window core in 1,262 lines against 13,198.

---

## 7. Their known problems in this area (do not inherit)

Taint and blocked actions:
- Calling the template's SetHasItem, SetReadable, UpdateCooldown, the game's CloseAllBags or OpenAllBags, or setting the bank panel type from addon code blocked item use for controller users until reload. CHANGELOG.md:1141,1175,1487,2841; Bags Items.lua:1574-1580; OpenClose.lua:172-200; Bank.lua:120-124.
- Buying a bank tab from addon code was blocked; the first bank visit showed a full, empty bank until BankFrame was left showable. CHANGELOG.md:2765,2677,2311; Bank.lua:170-175,414-438.
- HideUIPanel on a game window from addon code later blocked the world map and profession windows. CHANGELOG.md:342; Windows/Follow.lua:180-192.
- A protected game frame anchored to an own window made that window protected in combat. CHANGELOG.md:1431,1846; Craft/Window.lua:504-515.
- A craft call made after hiding the pressed button was blocked. CHANGELOG.md:2247; Craft/Make.lua:230-238.
- An OnShow script on a game chat button ran inside the game's call and tainted the rest of it; fixed by re-parenting to a hidden frame. Chat.lua:94-110. Ours hooks OnShow on chat frames (Chat.lua:443) and scripts on the scroll steppers (151): the same class of hook, on other frames. UNVERIFIED whether it can taint here; it is the first place to look if a chat error shows in 06.4.
- Clicks on player names, profession links and invites from an addon-owned message frame were refused by the game. CHANGELOG.md:908,963,1575,2144,2231. Does not apply to us while the game's frames show the lines.
- Rewriting chat history from an AddMessage hook broke the game's own call; TransformMessages broke item links. CHANGELOG.md:2569,3120; Tags.lua:13-15.
- Opening the game's edit box or setting the chat language from addon code tainted what was sent. CHANGELOG.md:855,1403,2092.
- Method hooks on GameTooltip produced errors on every mouseover; Hide and SetOwner from addon code tainted the world-cursor path. Tooltip.lua:127-131,215-219,1862-1867. THEIRS still hooks three tooltip methods in Rich style, against its own rule (Rich/Rich.lua:139-153).
- A tooltip adder that calls Show mid-fill caused double drawing. Bags Saved.lua:363-368.

Secret values (dungeons, battlegrounds):
- GetNumPoints, an edit box's font, focus and alpha, and a tooltip's GetPoint, width and height can read secret. CHANGELOG.md:543; Chat.lua:112-160,628-635; Tooltip.lua:2002-2018. Ours reads GetFont on tooltip lines and compares it (Tooltips.lua:32-37): UNVERIFIED whether a line that shows a secret returns a secret font; a pcall-free compare there would error. Check in 06.4.
- A pooled font string that once showed a secret keeps drawing wrong until reset. CHANGELOG.md:124,139,353; Style.lua:4643-4655.
- Message event filters are skipped for lines with a secret part, so a whisper sound from a filter was lost. Whisper.lua:3-5.

Behaviour:
- A 1 copper default undercut dragged prices down; default is now 0 and own and alt listings are matched. CHANGELOG.md:1070.
- A full scan loaded items for ever, then skipped thousands, until only gear waited for item data. CHANGELOG.md:878,912; Replicate.lua:84-90,142-145,243-268.
- Random-suffix items got another suffix's price; five saved tables and 260 lines later it is still locale-fragile. CHANGELOG.md:29,932,1013; AH Items.lua:35-295.
- Auto-sell sold set and quest greys. CHANGELOG.md:2881.
- Equipment-set items unsellable by default was reverted to opt-in. CHANGELOG.md:1472,1392.
- Saved inventories were overwritten with empty bags at logout. Bags Saved.lua:134-141. Ours writes on events during play and a failed scan writes nothing (Items.lua:437-447).
- The Hearthstone was listed on every alt in tooltips. CHANGELOG.md:561. Ours excludes it (ItemOwners.lua:19,53).
- Collect all took the wrong letter when the inbox shifted, and looped on a take the client kept refusing. CHANGELOG.md:2417; Mail/Inbox.lua:720-728,843-856.
- The mail ledger counted a multi-seller purchase twice; its per-day table has no bound. CHANGELOG.md:310; Mail/Ledger.lua:31-39.
- Stutter from item-info events re-reading whole lists (bags, auction, craft, ledger) was fixed four separate times with wait sets and retry caps. CHANGELOG.md:162,375,533,538. Ours funnels item loads through one ItemInfoLoaded callback and a next-frame redraw (Bags.lua:1248).
- Hiding a frame inside its own OnDragStop stopped nameplates and bubbles drawing until reload. CHANGELOG.md:1010; Box.lua:1094-1099.
- Open issue named in CONTRIBUTING.md: nameplates that vanish until reload, cause unknown (not this area).

---

## 8. Their tests for this area

Runner: LuaJIT, tests/run.lua, a 6,049-line fake client (tests/stub.lua) plus a fake world per area. Time and frames are stepped by hand. Not run by us.

What the fake client models that ours could learn from:
- Secrets as tables whose every operator and comparison raises, with widget methods that refuse them where the client does (stub.lua:7-35,138-163); a tooltip or font string that shows a secret reports secret sizes afterwards (717-822,1183-1187).
- A hardware-event counter raised only inside simulated clicks and key presses; purchase, post, cancel and craft fakes record a blocked action when it is zero (stub.lua:1425-1454; ahworld.lua:1153-1203; craftworld.lua).
- Template methods that mark a field as written by addon code unless inside a secure call, so a test can assert taint hygiene (test_bags.lua:129-143).
- Each world file states which behaviours were seen in the game and which are guesses (ahworld.lua:87-110; mailworld.lua:1-40).

Files and what they check:
- Bags, about 16,400 lines: test_bags.lua (180 tests: pools, fills, search language, combined stacks, shelf geometry, eased layouts, imports, bank), test_bags_more.lua (144: bank tabs, bag swaps, late icons, save debounce, no save in combat), test_bags_views.lua (55), test_bags_game.lua (13: parity with the game's bag), test_bags_cd.lua (6: cooldown text, controller hand-back around combat), test_bags_shelf.lua (5: nothing lost while items leave), test_bags_tickets.lua (10: sort direction, three speed tests), test_bags_tipcounts.lua (12: count rules, Hearthstone, adders never call Show), test_bag_reports.lua (7: one per player report).
- Auction house, about 10,000 lines on ahworld.lua (1,785): request runner (33), store (22), market maths (15), items (9), full scan (48), search (40), browse (23), buy incl. calls outside a click blocked (29), post (23), each page through the real window (34, 46, 23), tooltip incl. zero garbage on refill (28), window and swap (18, 2).
- Chat, about 10,000 lines: test_chat.lua (about 300: dressing, tags, URL filter, fades, "the watcher never re-sets what did not change", bubbles, history, copy, recall, box dedupe and kinds, link twins, spam, tabs, whispers, secret anchor count), test_chat_reports.lua (one per report), test_api_chat.lua (plugin API).
- Tooltip, 10,640 lines, 360 tests: test_tooltip.lua (108: skin, "no method hook on the tooltip object", placement, hide in combat, secret anchoring, once-per-frame work, coins, IDs), test_tooltip_rich.lua (167), test_tooltip_layout.lua (24), test_tips.lua (5).
- Mail: mailworld.lua (638) with its own self-test (8), test_mail.lua (about 75: following the game frame, collect incl. same-named letters and full bags, send state machine), test_mail_game.lua (15 parity), test_mail_ledger.lua (22), test_mail_postal.lua (5).
- Craft: craftworld.lua (590), test_craft.lua (about 110, incl. 9 speed tests counting reads and layouts), test_craft_game.lua (13 parity), test_craft_profit.lua (20).
- Cross-cutting: tests/test_guards.lua with tests/guards_allow.lua (hooks on game objects, pcall budgets per file), tests/test_lag.lua (per-frame work while idle), tests/test_secrets.lua (source scan). Not read in detail.

OURS for comparison: tests/test_bags.lua (56 tests), test_items (21), test_itemsync (15), test_itemowners (10), test_cheapest (14), test_vendor (16), test_supplies (19), test_trade (44), test_chat (18), test_tooltips (15), test_loot (36), test_professionguide (19), test_professions (6), test_skins (35); plus the touch-point check against the client source, which THEIRS lacks. No test file for Whispers.lua was found by name (UNVERIFIED: it may be covered in test_protocol.lua or test_automation.lua).

---

## 9. Open Roundoff boxes this area touches

| Box | What it is | Does their approach help? |
|---|---|---|
| 01.5, 01.6 | Watch right-click use after a bank visit; then remove the bag click probe | THEIRS confirms the 01.4 diagnosis independently: it reached the same rule (never call the game's bag open/close, never set the bank type) after the same symptom (CHANGELOG.md:1141-2841; OpenClose.lua:172-200; Bank.lua:120-124). It adds one more source of taint we still have: the three template methods in drawBagSlot (idea 1). That one is on the controller path only, so it does not by itself predict a failure of 01.5 with a mouse. It cannot close the box; only play can |
| 01.4 follow-up (Esc spent on the hidden bags) | Noted in the 01 progress log, no box | Idea 3 would remove it, if the bank check still reads true afterwards |
| 01.12, 01.13 | Buy slot through the game's button template; owner check | Same fix as THEIRS (Bank.lua:170-175; CHANGELOG.md:2765). Their second finding, the free first tab on a first visit, matches the 01 analysis of PurchaseFirstSlot; ours keeps BankFrame shown under a tiny frame (Bags.lua:1003-1006), which is their answer too. Supports closing 01.13 once seen in game |
| 01.10, 01.11 | Cost in a busy city | Nothing in this area runs per frame in ours. Their lag test (count per-frame work while idle) is a cheap guard to copy as an idea if 01.10 shows a real cost |
| 04.1 | Do unlearned recipes have a colour | THEIRS keeps learned recipes only (Craft/Data.lua:524-525), so it gives no answer |
| 04.6, 04.7 | Play a profession path, fix the notes | Idea 6 addresses the known weakness written in the 04 log ("not known: when a recipe turns yellow or green") and pre-mortem PM-1's "called an estimate". Their self-check (show a number only when table and client agree on the colour) is the guardrail to rebuild |
| 04.9 | Where reagents come from; does the game give reagents with the window closed | THEIRS reads reagents from C_TradeSkillUI.GetRecipeSchematic and caches them per recipe for the session (Craft/Data.lua:239,274-282), always with a profession window open (parked). It does not show whether the call answers with the window closed: UNVERIFIED, still needs 04.6 |
| 06.1 | Every skinned window in and out of combat (mail, auction, professions among them) | Ours only decorates, so their window-replacement bugs do not apply. Their lessons to hold while checking: no HideUIPanel on a game window, nothing of ours anchored to a protected game frame in combat |
| 06.4 | A dungeon with every part on | Their secret-value list for chat and tooltips (section 7) names the reads that turned secret in dungeons. Two of ours to watch: GetFont compare on tooltip lines (Tooltips.lua:32-37) and the OnShow hook on chat frames (Chat.lua:443) |
| 06.6 | Copy chat window place and drag | Equal feature; nothing to take |
| 08.2, 08.3 | Styling list rows B15 (bags and bank), B16 (item search), B17 (cheapest), B21 (copy chat), B22 (chat windows), B40 (tooltips) | Look only. Their bags put Sort in one tool row for bag and bank alike, which is the evenness B15 asks about. No code to take |
| 10.3 | No temporary tool left | The bag click probe (Bags.lua:226-259) goes with 01.6 |

Boxes this area does not touch: 02, 03, 05 (except that 05.9 gathering tooltips use the same post-call path as ItemOwners), 09.
