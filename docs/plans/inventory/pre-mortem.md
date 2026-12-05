# Pre-mortem records (Inventory plan)

## Subject 06: removing Desk's WoWWindowKit migration layer (box 06.4, 2026-12-04)

Failed future: after the removal, Desk either refuses to start on the owner's existing settings.json, or a crash leaves Windows' active window tracking on and the next start no longer repairs it, because the tracking record code that lived beside the legacy code went with it.

Evidence read: LegacyApp.cs, LegacyChooser.cs, Program.Main, TrayApp constructor, WindowTracking.cs, AppSettings.Load/JsonOptions, SelfTest groups legacy and tracking-marker, the owner's install folder and D:/repos/WoWWindowKit/dist.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-1 | High | Desk stops starting for the owner: settings.json still holds MigratedFrom, LegacyMarker and LegacyMarkerStamp after the properties are deleted. | Removing the properties makes those JSON keys unknown; a stricter reader would throw at startup. | [evidence: AppSettings.JsonOptions has no UnmappedMemberHandling, so System.Text.Json skips unknown keys] [evidence: the owner's settings.json has MigratedFrom set] | Before merge, only if a test loads a file with those keys | The settings fixture (it holds the three keys) must still load after the removal; the fixtures check compares every kept value and lists the three removed keys as the only difference; Save writes them no more. | 06.2; self-test group fixtures | Mitigated: the fixtures group checks the three keys are in the file, loads it, and compares every other key value for value and after a save (passes) |
| PM-2 | High | After a crash or kill, Windows' active window tracking stays on: the next start no longer reads Desk's own window-tracking.restore. | The record's file name constant (LegacyApp.MarkerName) and the TrayApp branch that chose between a blocked and a normal WindowTracking are inside the code being removed; deleting them whole loses the normal path or renames the file. | [evidence: TrayApp ownMarker = Path.Combine(BaseDirectory, LegacyApp.MarkerName); WindowTracking repairs from the marker in its constructor] [inference: a mechanical delete of LegacyApp breaks this] | Before merge: the tracking-marker self-test group, window-free | Move the name into WindowTracking first (same file name, window-tracking.restore), TrayApp always builds new WindowTracking(ownMarker); tracking-marker group passes unchanged before and after. | 06.2 first step; self-test group tracking-marker | Prevented: WindowTracking.MarkerName keeps the file name, TrayApp always builds new WindowTracking(ownMarker); tracking-marker group unchanged and passing |
| PM-3 | Medium | A fresh install starts with no settings, or asks a WoWWindowKit question, or exits. | The default-settings copy exists only inside LegacyApp.Begin's "start fresh" branch. | [evidence: Program.Main first-start block calls LegacyApp.Begin; Begin copies settings.default.json only for Choice.StartFresh] | Before production: smoke-test (packaged app starts with fresh settings) | A plain first-start step in Program copies settings.default.json and keeps the startup note about the 2560 x 1440 layouts; a new self-test check covers it (no settings.json -> the defaults, nothing asked); smoke-test still passes. | 06.2; new self-test check; smoke-test | Mitigated: AppSettings.CreateFromDefaults with settings-group checks (copies the defaults; bad or missing defaults throw and write nothing); smoke-test passes |

### Assumptions

- No old WoWWindowKit tracking record waits anywhere: D:/repos/WoWWindowKit/dist has no window-tracking.restore and the owner's settings say LegacyMarker null, so nothing is lost by dropping the apply/discard path. Checked 2026-12-04.
- WoWWindowKit no longer runs on this machine, so dropping the lease cannot let both apps fight over the windows. The owner removes the old app (manual step if it is still installed).
- Every WoW client title is "WoW n" or a class name, not "WOB n" (owner decision D004).

### Verdict

PROCEED WITH GUARDRAILS: the removal is sound; PM-1 to PM-3 travel with 06.2 as listed.

## Subject 09: splitting WindowManager (box 09.1, 2026-12-04)

Failed future: after the split, a swap hands focus straight back to the old main window, or a queued activation from before a cancelled swap still runs, because an order or a lock changed while the code moved between classes, and only the owner's live play shows it.

Evidence read: WindowManager.cs (all), implementation.md "Current architecture" (threads, lock table), SelfTest groups swaps, hover, live-tracking, activation, restart. On this desktop with Desk closed the full suite passes (296 checks), so it is the before-and-after guard.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-4 | High | Hover focus gives focus back to the old main right after a swap. | StartSwap's order (pointer anchor under focusLock, published settling, tracking hold, activation request, moves, settling with targets) changes when it calls into the new hover and layout parts. | [evidence: the comments in StartSwap on why each hold comes first] [inference] | Before merge: swaps, hover and live-tracking groups | Keep the order call for call; side-by-side read in the review; full suite before and after. | 09.1 | Mitigated: StartSwap keeps its order call for call (anchor, settling, hold, activation, moves, settling with targets); the full suite, swaps, hover and live-tracking included, gives the same 296 checks before and after |
| PM-5 | Medium | Two objects guard the same state with different locks, or a lock-free read moves inside a lock. | Fields and their locks split across classes; LayoutSettling (reads rectangles, compare-exchange) confused with the lock-free settling check under trackingLock. | [evidence: implementation.md lock table] [inference] | Silent; review only | Each lock lives in one class with every field it guards; the trackingLock check uses only the lock-free Published read. | 09.1; implementation.md | Mitigated: trackingLock and focusLock live in HoverFocus with every field they guard; the check under trackingLock uses only Swaps.Published; implementation.md names the new owners |
| PM-6 | Medium | A test sets a seam that nothing reads any more. | Seams renamed or moved; a leftover field with the old name keeps compiling. | [inference] | Before merge: build | No forwarding or leftover members on the manager, so every old name fails to compile; the full suite runs. | 09.1 | Prevented: the manager keeps no member with an old name, so a stale test seam fails to compile |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 17: layout per window type (box 17.3, 2026-12-04)

Failed future: after a Desk swap the team frame jumps to a default place or keeps the big-window spot in a small window, or an Undo in unlock mode writes a position into the layout of another window type, and the owner's carefully placed frames are lost again.

Evidence read: Profiles.lua (ACCOUNT proxy, LAYOUT, Wanted, mainChanged), ProfileShare.lua (fractions, batch, popup, undo), Unlock.lua (raw/step.db undo), 26 HB.db layout reads across Party, Lead, Dispels, Meters, Auras.

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-7 | High | A frame still reads or writes its position in the profile, so it ignores the layout set or its moves are lost on the next swap. | One of the 26 call sites (or a test seam) keeps HB.db.<layout key>. | [evidence: git grep count 26] [inference] | Before merge: grep + tests | A repo-wide grep for HB.db.<layout key> must be empty outside Profiles' own checks; tests move a frame, swap window type, and swap back. | 17.3 | Prevented: every reader and writer moved to HB.layout; repo grep for HB.db.<layout key> outside tests is empty; tests swap the window and the frame follows its layout |
| PM-8 | High | Undo in unlock mode after switching the edited set writes into the other set. | Unlock's step holds HB.db identity and rawget(HB.db); the preview switch changes HB.layout under it. | [evidence: Unlock.lua begin/changed/raw] | Before merge: test | Steps hold the layout table they were taken on; undo writes into that table; a test switches sets between move and undo. | 17.3 | Prevented: Unlock steps hold the layout table; a step of another layout is dropped, never written; test switches the edited layout between a resize and Undo |
| PM-9 | Medium | The window type flips (Desk swap) without a profile change and the frames are not redrawn, or redraw runs in combat on secure frames. | Redraw today hangs on the profile switch only. | [evidence: Profiles use()/redraw] [inference] | Before merge: test | A layout-set change redraws through the same REDRAW path, deferred to combat end like a profile switch. | 17.3 | Mitigated: a layout change redraws through the profile switch's redraw path; in combat HB.layout changes and the frames move when combat ends (test); in unlock mode the layout being edited stays until it closes (test) |
| PM-10 | High | A layout made or received in one window lands wrong in another (different UIParent size or UI scale), e.g. a healer layout edited in the big window or accepted there. | Positions are stored in raw UIParent units of the window that wrote them; Party passes offsets straight to SetPoint; partyScale lives in the profile. | [evidence: HB.ScreenSize, Party applyPosition, ProfileShare toFractions] (Codex) | Before merge: test with unequal UIParent sizes | Each set records the UIParent size it was written in (screen = { w, h }) and holds partyScale itself; when a set is used under another size it is fitted once (fractions, team frame in its own scale) and re-stamped; sending carries fractions; tests: edit in a 1600x900 UI, use in a 640x360 UI, and accept in big then use in small. | 17.3 | Mitigated: sets are stamped with their UIParent size and fitted when used on another (window type change, preview, UI scale or display change); the team frame position is stored in UIParent units (applied in its own scale), so partyScale no longer enters fitting; sending carries fractions; undo compares fraction strings (tests: 1600x900 to 640x360, UI scale change, refit is not an edit) |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 11: bag and bank window (box 11.1, 2026-12-05)

Failed future: with the Bag window on, the owner cannot use a potion from it in combat, or a right-click at the bank does nothing, or an alt's offline slot uses the item in this character's bag, and the game's own bags are gone so there is no way back without switching the part off.

Evidence read: Forever Mainline ContainerFrame.lua (ContainerFrameItemButtonMixin, ContainerFrameItemButton_OnClick, UpdateItems, ToggleAllBags), Mainline BankFrameTemplates.lua (BankPanelItemButtonMixin), Camelot BankFrame.lua and BankFrame.xml (CamelotBankItemButtonTemplate); BagBrother uiOverrides.lua and containerItem.lua (ideas only).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-11 | High | Using an item from the window is blocked or taints (in combat above all). | The bag number set as a plain field, or HaploBox calling an item action itself, makes the game see addon-touched arguments. | [evidence: ContainerFrameItemButtonMixin:SetBagID stores the bag as an attribute "to prevent bagID from tainting"] [evidence: research 00.5, SecretArguments AllowedWhenUntainted] | In production (owner, in combat) | Live bag slots are the game's template with SetBagID and SetID only; HaploBox never calls UseContainerItem or PickupContainerItem; buttons made out of combat. | 11.1, 11.2 | Prevented: live slots are the game template with SetBagID/SetID only; HaploBox never calls an item action; the owner used items in combat (11.2) |
| PM-12 | High | The game's bag or bank state and the window disagree: bags reopen invisibly, a deposit click does nothing. | Blizzard frames hidden with Hide, or the window tracking its own toggles instead of the game's. | [evidence: ContainerFrameItemButton_OnClick reads BankFrame:IsShown() and GetActiveBankType()] [evidence: ToggleAllBags decides from IsBagOpen] | Before merge (tests), then owner | Follow IsBagOpen after every bag function and frame show or hide; the window's close calls CloseAllBags or the bank close; BankFrame stays shown under a tiny frame; bank slots are the game's bank template (withdrawal is its own call). | 11.1 tests, 11.2 | Prevented: the window follows IsBagOpen; BankFrame kept shown; deposit and withdrawal worked for the owner (11.2) |
| PM-13 | Medium | HaploBox and Bagnon both take the bags over. | The part on by default while Bagnon is still installed. | [inference] | Before merge (test) | Off by default; off means no hooks and no reparenting (test); the owner switches it on after Bagnon is off. | 11.1, 11.2 | Prevented: off by default, no hooks while off (test); the owner removed Bagnon first |
| PM-14 | High | An offline slot acts on this character's item in the same bag and slot. | Reusing the live item template for offline data. | [inference] | Before merge (test) | Offline slots are plain buttons with no click; a test checks they are not the template and have no OnClick. | 11.1 tests | Prevented: offline slots are plain buttons with no click (test) |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 15: delete the cheapest item (box 15.1, 2026-12-05)

Failed future: the owner clicks Delete on the cheapest row and a different, valuable item is gone, because the bags changed between drawing the row and the click (loot arrived, a stack moved or merged, an item was used), and the click deleted whatever sat in that bag and slot.

Evidence read: Forever Blizzard_StaticPopup_Game GameDialogDefs.lua (DELETE_ITEM, DELETE_GOOD_ITEM call DeleteCursorItem after the game's own question), Classic EventImplementation.lua (DELETE_ITEM_CONFIRM shows those questions only for an item dropped on the world), Core.lua bagSpace, Loot.lua onUIError, Supplies.lua trade handling; the DeleteCheapestItem family notes (behaviour only).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-15 | Critical | A different item than the row shows is deleted. | The click acts on the row's bag and slot without checking that the slot still holds the same item and count, or deletes whatever the cursor holds. | [evidence: DeleteCursorItem deletes the cursor item with no question of its own; the game's questions come only from DELETE_ITEM_CONFIRM for a world drop] [inference: BAG_UPDATE can land between redraw and click] | Silent (the item is gone) | At the click: the cursor is empty; the slot still holds the row's item id, count and link and is not locked; the item passes every filter again; after the pick-up the cursor holds an item with the row's id; else nothing is deleted, the cursor is cleared and the window redraws. Tests for each changed case. | 15.1 tests | Mitigated: deleteRow checks cursor, slot (id, count, link, lock, filters), the cursor after the pick-up and after the delete; tests for other count, other item, locked, busy cursor, other item on the cursor |
| PM-16 | High | An item that must never be offered is listed and deleted (the Hearthstone, a quest item, a soulbound item, an item above Uncommon, an equipment set item). | A filter that reads an unknown or secret value as allowed. | [inference] | Before merge (tests) | Filters fail closed: an unreadable quality, binding, quest flag or set flag leaves the item out; the same filter runs at list time and at the click. | 15.1 tests | Prevented: listable() fails closed on unreadable quality, binding, lock, quest info, set flag or a missing API; tests for each |
| PM-17 | High | An item is deleted without a click on Delete, or the cursor keeps the item after a refused delete and a later action drops or deletes it. | A delete path reachable from an event (loot, trade, bag update), or a check after the pick-up that returns without clearing the cursor. | [inference] | Before merge (tests) | DeleteCursorItem is called from one place, the Delete button's click; events only show, hide or redraw (test: loot and trade events never delete); every refusal after the pick-up calls ClearCursor (test). | 15.1 tests | Prevented: one caller (the row's Delete OnClick); loot and trade tests count zero deletes; a refused or erroring DeleteCursorItem clears the cursor and never reports a delete |

### Verdict

PROCEED WITH GUARDRAILS.

## Subject 14: Desk merges item data on disk (box 14.2, 2026-12-05)

Failed future: after Desk's first merge, a toon logs in and loses its settings or its team. Or the merged characters vanish at the next logout. Or a later merge brings back data the game had already replaced, because Desk wrote a file the game was about to overwrite, or rewrote more than the item data.

Evidence read: SavedVariablesReader.cs (data-only parser, 2 MB cap, UTF-8 decode), LuaTable.cs, TeamSource.cs (account folders, account root from a running client or WtfFolder), TrayApp.RefreshTeam, AppSettings.ProcessNames, docs/item-data.md (team entries, own characters always win), Items.lua HB.ItemCharacters, ItemSync.lua (stored team entries: stamp, from, data).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-18 | Critical | HaploBoxDB or HaploBoxTeam (settings, profiles, the team) changes or is lost in an account's file. | Desk re-serializes the whole file, or its splice of the item data shifts the bytes around it. | [evidence: the three account-wide variables share SavedVariables/HaploBox.lua (HaploBox.toc)] [inference] | Silent until a toon logs in | Desk replaces only the byte span of the top-level HaploBoxItems value; every other byte stays. Before writing, the new bytes are parsed: every other top-level variable must equal the original, value for value, and HaploBoxItems must equal the merged model. After writing, the file is read back and compared; on any mismatch the backup goes back. Self-test checks the bytes outside the span are identical. | 14.2 tests | Prevented: only the HaploBoxItems span is replaced; Valid() compares every top-level value before staging and after the read-back; self-test checks bytes outside the span are identical |
| PM-19 | High | The merge is lost, or the file is torn. | A client was running (it rewrites the whole file at logout or /reload), one started during the merge, or the file changed between the read and the write. | [evidence: D008; the game writes SavedVariables at logout] | Silent | No process with a Settings.ProcessNames name runs, checked before the read and again before each replace. The file length and write time must still match the read. Desk writes a temp file in the same folder, then File.Replace; HaploBox.lua.desk-backup holds the old bytes. | 14.2 tests | Mitigated (review: byte-for-byte snapshot compare instead of length and time; client check right before File.Replace; File.Replace backup = displaced file; guarded atomic rollback). Self-test: client running, client starting after staging, same-length same-time edit, last-moment edit put back exactly, read-back failure with and without a client. Residual: a launcher starting WoW in the milliseconds before the replace (documented) |
| PM-20 | High | An own character's data is replaced by an older copy, or stale data keeps returning. | The merge ignores own-characters-win, or compares stamps wrongly. | [evidence: docs/item-data.md own characters always come from chars; newest stamp wins in team] | Before merge (tests) | Keys in the file's own chars are never written to its team. A team entry is replaced only by a strictly newer stamp (the newest scanned time of the record). Account bank data is never merged. A second merge writes nothing (idempotent test). | 14.2 tests | Prevented: own keys skipped, strictly newer only, account bank never copied; self-test for each and for a second run writing nothing |

### Verdict

PROCEED WITH GUARDRAILS.

## Close-out sweep: one shared item info reader (subjects 10-18 close-out, 2026-12-05)

Failed future: after the bag window, the delete window and the item search share one item info reader, the search hangs on "Loading item names...", or the delete window lists an item whose price or class it could not read.

Evidence read: Bags.lua, Cheapest.lua and ItemOwners.lua item info readers and their ITEM_DATA_LOAD_RESULT handlers (Codex #369).

### Prediction register

| ID | Severity | Failure | Cause | Basis | Predicted detection | Guardrail | Plan refs | Resolution |
|---|---|---|---|---|---|---|---|---|
| PM-21 | Medium | Cross-character search stays on "Loading item names..." after the bag window asked for the same item. | A missing or throwing loader leaves the shared entry pending, or a load result arrives before pending is recorded. | [evidence: ItemOwners.lua requestItem told a refused request from a pending one] | Before merge (tests) | Mark loading before the request; clear it on a refused request and on either result; tests for two consumers of one id, missing and throwing loaders, and an answer during the call. | close-out sweep unit; tests/test_iteminfo.lua | Prevented: loading set before the request, cleared on refusal and either result; tests for two consumers, missing and throwing loaders, an answer during the call |
| PM-22 | High | The delete window lists or deletes an item whose price or class it cannot read. | The shared reader treats a named item with unreadable price or class as complete, or stops asking for it. | [evidence: Cheapest.lua itemInfo failed closed on price and class] | Before merge (tests) | The reader asks while name, quality, price or class is unreadable and returns those fields as nil; Cheapest lists only with name, price and class, at list time and again at the click; partial-data test. | close-out sweep unit; tests/test_cheapest.lua | Prevented: the reader asks while name, quality, price or class is unreadable; Cheapest lists only with all three, at list time and at the click (partial-data test) |

## Captain Hindsight calibration (subjects 10-18, 2026-12-05)

| ID | Outcome | Observed impact | Actual detection | Mitigation and severity |
|---|---|---|---|---|
| PM-11 | Prevented Prediction | none | owner check 11.2 (in combat) | effective; High was right for combat use |
| PM-12 | Prevented Prediction | none | tests, then owner 11.2 | effective |
| PM-13 | Prevented Prediction | none | test | effective; Medium right |
| PM-14 | Prevented Prediction | none | test | effective |
| PM-15 | Prevented Prediction | none | tests; owner 15.2 | effective; Critical right for the stakes |
| PM-16 | Prevented Prediction | none | tests | effective |
| PM-17 | Prevented Prediction | none | tests | effective |
| PM-18 | Prevented Prediction | none: every account kept settings and team after the first real merge | self-test; owner 14.3 | effective |
| PM-19 | Inconclusive | none seen | self-test | the launcher race stays possible; horizon not elapsed |
| PM-20 | Prevented Prediction | none | self-test | effective |
| PM-21 | Prevented Prediction | none | tests | effective |
| PM-22 | Prevented Prediction | none | tests | effective |

| ID | Subject | What happened | Why it was missed | Future lesson |
|---|---|---|---|---|
| CH-MISS-1 | 10 | Item data stayed empty on every account: the key needed a realm name WoW Forever does not give. Found by the owner, twice. | The identity call was taken from other clients, never checked on Forever; tests stubbed a realm. | Check every API a saved key depends on in the target client's source, and test with it missing. |
| CH-MISS-2 | 11 | A redraw on the item pickup hid and showed every button, ending the drag. Found by the owner. | The pre-mortem looked at clicks and taint, not at a redraw during a drag. | A redraw while the cursor holds something must not hide the buttons it keeps. |
| CH-MISS-3 | 11 | The window did not move: its drag header sat at the window's frame level. Found by the owner. | A program lesson already named this; it was not read before building the header. | Read the program lessons on mouse frames before adding one. |
| CH-MISS-4 | 15 | In the close-out refactor, an unrelated item's info settled a waiting delete early. Found by Codex in review. | PM-21/22 looked at the reader's loading state, not at what each subscriber's handler does. | When a shared callback replaces a per-module event filter, check every subscriber's handler for side effects beyond a redraw. |
| CH-MISS-5 | 10 | A bank tab still loading showed 0 slots, and the scan replaced a filled tab with nothing. Found by Codex in review, before merge. | The keep-the-last-read rule covered unreadable calls, not a readable but not yet loaded answer. | Treat a count that can mean "not loaded yet" as unreadable, never as empty. |
| CH-MISS-6 | 11 | The categories view could show an occupied slot as the only empty drop target: an unreadable slot counted as empty, and a reopened window reused placements from before it was hidden. Found by Codex in review, before merge. | The hold-still design was checked for one open view, not for unreadable reads or a hide between. | Count only a successful empty read as empty; tie frozen placements to the open view and drop them when it hides. |
