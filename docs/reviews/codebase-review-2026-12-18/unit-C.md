# Unit C: addon inventory, screen info, skins, training

Codebase review 2026-12-18. Reviewed copy: the frozen copy of commit 9eac7ef. Paths are relative to the repository root; line numbers are those of the copy. Standard entries (S-n) refer to `00-profile-and-standard.md`.

## 1. Scope and method

**Read in full (37 files, about 11,800 lines):** Items.lua, ItemSync.lua, ItemOwners.lua, Cheapest.lua, Vendor.lua, Loot.lua, Supplies.lua, Flights.lua, Streamer.lua, Tooltips.lua, Chat.lua, Bags.lua, Minimap.lua, MinimapMath.lua, MapButtons.lua, DataBars.lua, Interface.lua, WorldMap.lua, Skins.lua, the 15 adapters under Skins/, Training.lua, TrainingTab.lua. Also read in full for context: `00-profile-and-standard.md`, docs/compliance.md, docs/item-data.md, desk/src/HaploBoxDesk/ItemMerge.cs (the Desk side of the HaploBoxItems contract; read only, not built).

**Sampled:** FlightData.lua (generated; header and first entries), Training/Mage.lua (data; header and first levels), docs/code-rules.md (the first 30,000 of 39,000 characters), README.md (the sections for this unit's parts), tests/blizzard/contracts.json (the entries this unit's files name), Core.lua (the message policy, `accepted`, `HB.Whisper`, `HB.SendText` only), Style.lua (`S.Border` only), the test files of this unit (titles of every test; bodies where a finding needed them), docs/code-review-2026-12-04.md and docs/cleanup-audit-*.md (searched for each candidate finding so that nothing recorded as fixed is repeated).

**Host behaviour** was checked against the game UI source in `D:/repos/HaploBox-refs/clones/wow-ui-source-forever`, never from memory. Checked there: `GetInboxItem` returns (MailFrame.lua:712), `GetTrainerServiceInfo` and `BuyTrainerService` (Blizzard_TrainerUI.lua:777), four StaticPopup frames (GameDialog.xml:348-365), the sticky read after a send (ChatFrameEditBox.lua:442), the loot button's `LootSlot` call and `LootFrame.ItemLooted` (LootFrame.lua:76-86), the roll buttons' `RollOnLoot` call (GroupLootFrame.xml:7), the `macrotext` attribute (SecureTemplates.lua:459), the chat edit box anchors (FloatingChatFrame.xml:558-559), and the re-parenting of a popup each time it is shown (Blizzard_StaticPopup/StaticPopup.lua:417, :909; Blizzard_SharedXMLBase/FrameUtil.lua:304-310).

**Commands run** (all read-only against the copy; nothing was written to the copy, and the whole suite was not run):

| Command | Result |
|---|---|
| `wc -l` over the scope files | 11,843 lines |
| `rg` in Core.lua for `RegisterComm`, `POLICY`, `accepted`, `Whisper`, `SendText` | Policy: `P` and `Sm` leader only, `X` team only and whisper only; the check is by name (Core.lua:1801-1809) |
| `rg "Coalesce"` over docs/code-rules.md and *.lua | No hit (see section 5, Documentation quality) |
| `rg -i` for each candidate finding in docs/code-review-2026-12-04.md and docs/cleanup-audit-*.md | None of the findings below is recorded there |
| `rg "luacheck:"` over the scope files | One inline pair: Chat.lua:309, :319 |
| `python run_scratch.py <copy> scratch_flights.lua` in `<scratch>/C` (loads stubs, the TOC files and helpers as `fresh()` in tests/run.py does, then one scratch file) | 1 pass (baseline), 4 fail: C-F1 reproduced (three run-time conditions; the fourth scenario is a test artefact, see C-F1) |
| `python run_scratch.py <copy> scratch_items.lua` | 4 pass, 2 fail. Pass: a Desk team entry is read and compared correctly; a text stamp or a non-table team entry does not stop a digest; a far-future stamp is kept. Fail: C-F2 and C-F3 reproduced |
| `python run_scratch.py <copy> scratch_items2.lua` | 2 controls pass (well-formed requests are answered); the malformed-record case reports 0 answers for the later well-formed request (C-F3) |

Scratch files: `<scratch>/C/run_scratch.py`, `<scratch>/C/scratch_flights.lua`, `<scratch>/C/scratch_items.lua`, `<scratch>/C/scratch_items2.lua`.

## 2. Architecture notes

- Every file in scope is one part made with `HB.NewModule` (for example Flights.lua:5, ItemSync.lua:12, Skins.lua:399); events, message kinds and hooks are registered in `OnEnable`. No file in scope registers an event or a message kind at file load. TrainingTab.lua:119 calls `HB.SpellbookPages.Add` at file load; it passes a `shown` function that asks `HB.IsModuleOn("training")`, and SpellbookPages.lua (not in this unit) builds the tab only when `shown()` is true (SpellbookPages.lua:159).
- **Item data** has one owner per layer: Items.lua records and indexes (`HaploBoxItems.chars`), ItemSync.lua exchanges records between team members (`HaploBoxItems.team`), ItemOwners.lua, Bags.lua and Cheapest.lua read. The Desk writes `team` entries only for keys this account does not own and only when strictly newer (ItemMerge.cs:151-155); the addon's reader accepts exactly that shape (scratch test, passed).
- **Team messages in this unit:** `P` (leader's flight, Flights.lua:357), `Sm` (streamer mode, Streamer.lua:132), `X` (item data, ItemSync.lua:360). The core checks the sender by name and the channel by kind; ItemSync adds a group check at arrival (ItemSync.lua:348) and again at each send.
- **Actions with a cost** (delete an item, sell, repair, train, trade, take a flight) run from one hardware event or one game event each. Cheapest, Vendor and Supplies re-read the slot, the cursor and the session at the moment of the action. Flights is the exception (C-F1).
- **Screen info and skins** touch game frames with post-hooks, alpha changes and own child frames; frame moves wait for the end of combat (`Kit.WhenSafe`, `HB.AfterCombat`). Two writes to game tables remain: C-F5 and C-M2.

## 3. Capability traceability

Classification of every row: documented-current (README.md states it as present).

| Capability (README.md line) | Status | Wired-usage evidence |
|---|---|---|
| Bag and bank window, offline characters, sort, bag bar (112-124) | Implemented | HaploBox.toc:96; Bags.lua:23; tests/test_bags.lua |
| Item data (308) | Implemented | HaploBox.toc:93; Items.lua:9; tests/test_items.lua |
| Item data from the team (309) | Implemented; Partial for a very large record (C-F2) | ItemSync.lua:12, :360; tests/test_itemsync.lua |
| Item owners on tooltips, item search (310) | Implemented | ItemOwners.lua:10, :14; tests/test_itemowners.lua |
| Delete cheapest item (313) | Implemented | HaploBox.toc:97; Cheapest.lua:17; tests/test_cheapest.lua |
| Vendor, summon and trainer (244) | Implemented; README: "Not yet checked in the game" | HaploBox.toc:51; Vendor.lua:7; tests/test_vendor.lua |
| Free-for-all loot, loot prompts (235, 283) | Implemented | HaploBox.toc:39; Loot.lua:11; tests/test_loot.lua |
| Conjured supplies, ammo, trade fill (34, 37) | Implemented | HaploBox.toc:92; Supplies.lua:43; tests/test_supplies.lua, test_ammo.lua, test_trade.lua |
| Followers fly where the leader flew, "within 2 minutes" (242); "flights ... come only from that leader" (506) | Implemented; Incorrect at the edges (C-F1) | Flights.lua:91-96, :357; tests/test_protocol.lua:109 |
| Flight timer bar (242) | Implemented; README: "Not yet checked in the game" | Flights.lua:98 onward; tests/test_flights.lua (20 tests) |
| Streamer mode keeps the game's popups (182) | Partial (C-F4); README: "Not yet checked in the game" | HaploBox.toc:110; Streamer.lua:12, :48-57; tests/test_streamer.lua |
| Tooltip look (255, 326) | Implemented | HaploBox.toc:109; Tooltips.lua:10; tests/test_tooltips.lua |
| Chat look and tools (170) | Implemented; README: "Not yet checked in the game" | HaploBox.toc:50; Chat.lua:17; tests/test_chat.lua |
| Minimap, gatherer map (152-154) | Implemented; gatherer map "Not yet checked in the game" | HaploBox.toc:45-46; Minimap.lua:76; tests/test_minimap.lua |
| Minimap button bag (158) | Implemented | HaploBox.toc:48; MapButtons.lua:11 |
| XP and reputation bars (166) | Implemented | HaploBox.toc:49; DataBars.lua:12 |
| Interface and camera (174) | Implemented; README: "Not yet checked in the game" | HaploBox.toc:64; Interface.lua:9; tests/test_interface.lua |
| World map (162) | Implemented; README: "Not yet checked in the game" | HaploBox.toc:65; WorldMap.lua:9; tests/test_worldmap.lua |
| Skins (257, 328) | Implemented | HaploBox.toc:17-32; Skins.lua:399; tests/test_skins.lua |
| Training list, tab, team counts (245, 292) | Implemented | HaploBox.toc:53-63; Training.lua:9; TrainingTab.lua:119; tests/test_training.lua, test_training_tab.lua |

No capability in this unit is documented but absent, and no shipped part in this unit lacks a README row, except the bag probe (C-M1).

## 4. Findings register

Counts: Critical 0, High 0, Medium 1, Low 5.

### C-F1: A queued follow-flight runs without a second check
- **Severity, gap type, category:** Medium; Incorrect; security and trust.
- **Location:** Flights.lua:57-77 (`tryPendingFlight`), :81-89, :91-96 (`onLeaderFlight`), :25 (`PENDING_FLIGHT = 120`).
- **Expected:** S-7: the sender is checked when the message arrives "and again when a queued action runs". docs/compliance.md:76 and README.md:506: a follow-flight comes only from the stored leader. The setting `followFlights` (Flights.lua:10) decides whether a follower flies.
- **Actual:** `onLeaderFlight` checks the setting, the leader and the text once, then stores the destination for 120 seconds. `tryPendingFlight` runs when the flight map opens and calls `TakeTaxiNode` with no check of the setting, of who leads now, or of the group. Nothing clears the stored flight when the team, the leader or the group changes.
- **Failing condition:** the leader takes a flight; within 120 seconds the follower (a) switches "Fly to the leader's flight destination" off, or (b) gets another stored leader, or (c) leaves the group; then the follower opens a flight map on which the destination is reachable. The follower flies and pays the fare.
- **Standard entry:** S-7 (Mandatory); S-6 through docs/compliance.md.
- **Root cause:** the validation lives only in the arrival handler; the queued state carries no sender and is not tied to a team or roster change.
- **Evidence:** scratch test `scratch_flights.lua`: baseline passes; "followFlights switched off after the message", "another leader stored after the message" and "group left after the message" each fail with "flights taken: expected 0, got 1". The fourth scenario (leader not in the group at arrival) also fails in the stub, but the game delivers a PARTY or RAID message only from a group member, so that one is a test artefact and is not part of this finding.
- **Safeguards checked:** the core policy for `P` (leader by name, group channel only; tests/test_protocol.lua:109 covers arrival); the 120-second limit; the flight is dropped when already on a taxi (Flights.lua:60); the trigger still needs the follower's own click on a flight master, so the one-click rule holds.
- **Reproduction:** `python run_scratch.py <copy> scratch_flights.lua` in the scratch directory.
- **Confidence:** Confirmed.
- **Impact:** an unwanted flight and its fare on one follower, at most once per leader flight, inside a 2-minute window. No effect outside the team.
- **Recommended correction:** in `tryPendingFlight`, drop the stored flight unless `HB.db.followFlights` is on and the stored sender still passes `HB.IsLeaderName` and is in the group; store the sender with the destination. Clear the stored flight when the part is switched off.
- **Effort:** S. **Regression risk:** Low (adds checks before one call).

### C-F2: A character's item record above 128 pieces is never sent, with no message
- **Severity, gap type, category:** Low; Partial; reliability.
- **Location:** ItemSync.lua:16 (`LIMIT = 128`, "about 29 KB"), :298-307 (`pump`).
- **Expected:** README.md:309: the bag window's character menu "shows every team character"; docs/item-data.md:54 states the limit of 128 pieces but not what happens above it.
- **Actual:** `HB.SendText` refuses a text above the limit and calls the fail callback, which is `finished`. No piece goes out, no line is printed on either side, and the requester asks again at every later digest.
- **Failing condition:** an encoded record above about 29 KB. Plain items are stored as short ids, so this needs several hundred slots that hold full item strings (enchanted or random-suffix items).
- **Standard entry:** S-7 (bounded transfer is correct; the silent permanent failure is the gap).
- **Root cause:** the same callback serves success and failure, and the limit has no user-visible outcome.
- **Evidence:** scratch test `scratch_items.lua`, "a record above 128 pieces": record of 46,745 bytes (882 bank slots with full item strings), pieces sent 0, lines printed 0.
- **Safeguards checked:** tests/test_itemsync.lua:78 sends a full record of realistic size below the limit; no test goes above it.
- **Reproduction:** `python run_scratch.py <copy> scratch_items.lua`.
- **Confidence:** Confirmed (behaviour); the likelihood in real play is low.
- **Impact:** that character never appears on other accounts' bag menu and item tooltips; a small request repeats every few minutes.
- **Recommended correction:** on a refusal for size, print one line on the sender naming the character, and remember the key so that the same request is not queued again in this session; document the outcome in docs/item-data.md.
- **Effort:** S. **Regression risk:** Low.

### C-F3: One malformed own record stops all item-data answers for the session
- **Severity, gap type, category:** Low; Incorrect; reliability.
- **Location:** ItemSync.lua:303-305 (`busy = true` before `encode` is evaluated), :68-95 (`pairsText`, `encode`).
- **Expected:** S-9: saved data is not indexed without a type check; a bad record costs that record only.
- **Actual:** `encode` reads the saved record's inner tables without type checks. When it raises an error, `busy` is already true and `finished` never runs, so `pump` returns at line 299 for every later request until the next login or reload.
- **Failing condition:** a record in `HaploBoxItems.chars` whose bag, bank or list field is not a table (a damaged or hand-edited saved file), and a team member asks for it.
- **Standard entry:** S-9 (Recommended).
- **Root cause:** state is changed before the fallible step, and the encoder trusts a shape that the reader side (`buildIndex` in Items.lua, `decode` in ItemSync.lua) does validate.
- **Evidence:** scratch tests: with a record `{ bags = { [0] = "x" } }`, a request for it and then a request for a well-formed record produce 0 answers; the two control tests without the bad record are answered.
- **Safeguards checked:** `onRequest` and `pump` check that the record itself is a table (ItemSync.lua:302, :311); the core runs handlers under `pcall`, so the error does not surface, which also hides the stuck state.
- **Reproduction:** `python run_scratch.py <copy> scratch_items2.lua`.
- **Confidence:** Confirmed.
- **Impact:** the team stops receiving this account's item data for the session; no message.
- **Recommended correction:** build the text first (`local ok, text = pcall(encode, job.key, rec)`; on failure go to the next job) and set `busy` only when a send starts; or make `encode` skip non-table fields as `buildIndex` does.
- **Effort:** S. **Regression risk:** Low.

### C-F4: Streamer mode hides a game popup that opens while it is on, in combat until combat ends
- **Severity, gap type, category:** Low; Partial; correctness.
- **Location:** Streamer.lua:48-57 (`moveKept`), :70 (one look per second).
- **Expected:** README.md:182: streamer mode "keeps ... the game's questions that need an answer: the popups (resurrect, summon, trade, group invites)".
- **Actual:** the game sets a popup's parent again each time it shows one (StaticPopup.lua:417 `dialog:SetParent(GetAppropriateTopLevelParent())`, and :909), which is UIParent (FrameUtil.lua:304-310). UIParent is hidden while the mode is on, so the popup is invisible until the next `moveKept`, which runs once per second and returns at once in combat (Streamer.lua:49).
- **Failing condition:** the mode is on and a popup opens: invisible for up to 1 second out of combat; invisible for the rest of the fight when it opens in combat (a summon, a group invite, a bind-on-pickup question).
- **Standard entry:** S-3 (the in-combat skip is correct for frames with protected children; the gap is the claim).
- **Root cause:** the design moves kept frames once and looks again for new ones; it does not account for the game moving a kept frame back on every show.
- **Evidence:** UI source lines above; tests/test_streamer.lua:90-109 covers a new frame joining within a second and never in combat, and its stub does not model the game's re-parenting.
- **Safeguards checked:** the one-second ticker does pick the popup up again out of combat (it scans UIParent's children each time); whether a popup frame may be re-parented in combat by addon code was not established.
- **Reproduction:** not reproduced (needs the game's popup code; the README marks the part "Not yet checked in the game").
- **Confidence:** Strong inference.
- **Impact:** a follower in streamer mode can miss a question that arrives during combat until combat ends; popups with a timeout may expire meanwhile.
- **Recommended correction:** post-hook the popup's `OnShow` (or `StaticPopup_SetUpPosition`) to move it to the holder at once when out of combat, and state the in-combat limit in the README; include the check in the part's manual in-game test.
- **Effort:** S. **Regression risk:** Low to Medium (a hook on the popup path; verify in the game).

### C-F5: A write to a game table sits under an inline lint ignore and outside the recorded contract
- **Severity, gap type, category:** Low; Undocumented; compatibility.
- **Location:** Chat.lua:304-321 (`stickyTypes`; `info.sticky = 0` at :313, restore at :315; `-- luacheck: push ignore 122` at :309).
- **Expected:** S-4: no writes to game tables except a field the contract records as needed; S-11: no inline ignore that hides a real warning; S-15: every touch point carries a `blizzard: <id>` tag whose contract lists its symbols.
- **Actual:** the code sets `ChatTypeInfo.CHANNEL.sticky`. The write is deliberate and analysed in docs/plans/screeninfo/pre-mortem.md (PM-9), and the game does read the field (ChatFrameEditBox.lua:442). The contract `chat-frames` (tests/blizzard/contracts.json:852-862) does not list `ChatTypeInfo`, so the contract check cannot report a change to that table, and the inline ignore is the only one in this unit.
- **Failing condition:** a client patch renames or restructures `ChatTypeInfo` or its `sticky` field: the contract check stays green.
- **Standard entry:** S-4, S-11, S-15 (all Mandatory).
- **Root cause:** the exception was decided in a plan document and not carried into the contract file.
- **Evidence:** the lines above; `rg "luacheck:"` over the scope; the contract entry.
- **Safeguards checked:** the code keeps and restores the game's value, touches only `CHANNEL` (Chat.lua:41), and runs only with the setting on.
- **Reproduction:** read contracts.json entry `chat-frames`; `ChatTypeInfo` is absent.
- **Confidence:** Confirmed for the gap. Whether the write taints the chat edit box's later protected calls: Unable to verify outside the game.
- **Impact:** a maintenance blind spot for patches; a possible taint source that only an in-game check can rule out.
- **Recommended correction:** add `ChatTypeInfo` (field `sticky`) to the contract with the reason, and tag the function with its contract id; keep the ignore only with that record beside it.
- **Effort:** S. **Regression risk:** None (data and comment).

### C-F6: The training list is rebuilt on every spell event, twice while the tab is drawn
- **Severity, gap type, category:** Low; Incorrect; performance.
- **Location:** Training.lua:384 (`SPELLS_CHANGED`, `LEARNED_SPELL_IN_TAB` each call `recount()`), :278-285, :181 (`HB.Training.Mine`), :46 (`CopyTable` per spell); TrainingTab.lua:69.
- **Expected:** S-10: work per event burst is bounded; a burst of events leads to one rebuild.
- **Actual:** each event runs `summary`, which builds the whole class list (a copy of every spell entry) and reads the recipes; `recount` then calls `RedrawTab`, whose `draw` builds both again. The game sends `SPELLS_CHANGED` several times in a row at login and when spells are learned ("Train all" learns many in one frame).
- **Failing condition:** any burst of spell events; cost is one or two full list builds per event.
- **Standard entry:** S-10 (Recommended).
- **Root cause:** no shared "once per frame" step between the event and the rebuild; `draw` does not reuse the list `summary` built.
- **Evidence:** the lines above. Not measured.
- **Safeguards checked:** the stats send is skipped when the counts did not change (Training.lua:282-283).
- **Reproduction:** not run; count calls to `HB.Training.Mine` while firing `SPELLS_CHANGED` ten times in one frame.
- **Confidence:** Strong inference (no measurement; a class list has about 200 entries, so the cost is small).
- **Impact:** short allocation spikes at login and at the trainer, on five clients on one machine.
- **Recommended correction:** on the events, mark the counts stale and run `recount` once on the next frame (one `C_Timer.After(0, ...)` behind a flag).
- **Effort:** S. **Regression risk:** Low (tests that fire the event must advance one frame).

**Examined and not reported as findings:** the loot prompt pairing (Loot.lua:235-273): a prompt is settled one frame after it is raised, so a later click on another slot cannot confirm it. ItemSync accepts any stamp up to 4e9 from a grouped team member for a key this account does not own, and team entries are never pruned (ItemSync.lua:279-285; scratch test "a peer's digest can claim any key" passed); the sender is one of the owner's team characters, so this is noted as a trust assumption only. Vendor accepts a summon from anyone, as documented (README.md:244).

## 5. Code-health assessment

| Check | Rating | Scope and method | Evidence | Limits |
|---|---|---|---|---|
| Stack idioms | Good | All files read | Post-hooks only (`hooksecurefunc`, `HookScript`); secret checks before compares (ItemOwners, Skins `usable()`); combat deferral through `HB.AfterCombat` and `Kit.WhenSafe` | Taint effects cannot be run outside the game |
| Dead and stale code | Acceptable | All files read; `rg` for "probe", "Temporary" | One shipped temporary diagnostic (C-M1); no other dead branch found | Unused exports across units not traced |
| Stale assumptions | Acceptable | Host calls checked against the UI source | All checked signatures match; one design assumption does not hold (C-F4) | Only the calls listed in section 1 were checked |
| Duplication | Acceptable | `rg` for helper names across the unit | Small helpers repeated in four files (C-M3) | Windows scaffolding compared by reading only |
| Parallel paths | Acceptable | Same | Two cursor guards with different failure behaviour (C-M3) | |
| Over-engineering | Good | All files read | No unused option, layer or flag found; Skins engine is one small table of adapters | |
| Under-structure | Acceptable | File sizes and section layout | Bags.lua (1,228 lines) and Supplies.lua (707) hold several concerns but are sectioned and tested | Judgement by reading |
| Unsafe or incomplete code | Acceptable | All files read; three scratch runs | C-F1, C-F3; costly actions otherwise re-validate at run time | |
| Deprecated or removed APIs | Good | UI source checks in section 1 | No call to an API absent from the Forever source found | Sampled, not every call |
| Modularity and coupling | Good | Module boundaries and message kinds | One owner per data layer; no file in scope reaches into another's locals | |
| Folder layout | Good | TOC and tree | Skins/ and Training/ group adapters and data; generated data is marked "Do not edit" | |
| Naming | Good | All files read | Names say what they hold; no misleading name found | |
| Comments | Good | All files read | Comments give constraints and reasons; one "Temporary" comment (C-M1) | |
| Documentation quality | Acceptable | README sections against code | Claims match except C-F1, C-F2, C-F4; the standard's S-10 cites a helper `HB.Coalesce` that no Lua file or docs/code-rules.md defines | docs/code-rules.md read to 30,000 characters |
| Consistency | Acceptable | Same call in several files compared | `tip:GetUnit()` guarded in two files and not in a third (C-M4) | |
| Generated-code smells | Good | All files read | No placeholder, repeated boilerplate block or unexplained defensive layer found | |

### C-M1: A temporary bag-click probe ships in the bag window
- **Check:** Dead and stale code. **Location:** Bags.lua:222-255, :281, :483; tests/test_bags.lua:1025-1052.
- **Observation:** code marked "Probe ... Temporary." hooks every live bag slot, watches `GLOBAL_MOUSE_UP`, and prints a "bag probe:" line in chat. No README row, roadmap item or manual action names it or says when it goes.
- **Rule:** S-14 (no old paths), S-16 (comments carry no history or temporary state).
- **Cost:** two hooks per slot and a chat line the user cannot switch off; a test that pins diagnostic output.
- **Labels:** Confirmed; Low; Undocumented.
- **Suggested change:** remove the probe, its call sites and its test, or record it as a planned check with an owner and an end condition.
- **Effort:** S. **Benefit:** Medium. **Regression risk:** Low.

### C-M2: The tooltip look writes a field on a game frame
- **Check:** Unsafe or incomplete code. **Location:** Tooltips.lua:66-70; Style.lua:316-329 (`frame.hbBorder = b`, `bordered[frame]`).
- **Observation:** `HB.Style.Border` is called with the game tooltip's `NineSlice`; it stores `hbBorder` on that frame. Skins.lua draws on its own child frame instead (Skins.lua:84). The contract `tooltip-style` (contracts.json:977-989) does not record the field.
- **Rule:** S-4 (its bad example is "`frame.field = x` on a game frame"; exception: a field the contract records).
- **Cost:** a private key on a game frame; effect on the game's own code: Unable to verify outside the game.
- **Labels:** Confirmed (the write); Low; Undocumented.
- **Suggested change:** give the tooltip an own child frame for the border, as the skin engine does, or record the field in the contract with the reason.
- **Effort:** S. **Benefit:** Medium. **Regression risk:** Low.

### C-M3: Small helpers repeated across the inventory files
- **Check:** Duplication; Parallel paths. **Location:** `CC()` at Items.lua:117, Cheapest.lua:40, Supplies.lua:274, Bags.lua:61; `cursorEmpty` at Cheapest.lua:109-113 and Supplies.lua:330; `TRADE_SLOTS = 6` at Cheapest.lua:36 and Supplies.lua:230; `HEARTHSTONE = 6948` at Cheapest.lua:33 and ItemOwners.lua:18.
- **Observation:** four identical one-line helpers and two constants are repeated. The two cursor guards differ: Cheapest's returns false when the API is missing or raises (fails closed); Supplies' returns true when the API is missing and is not protected.
- **Rule:** S-13 (shared helpers); the code-rules helper table has no entry for these.
- **Cost:** a change to the trade slot count or the cursor rule must be made in two places; the guards can drift further.
- **Labels:** Confirmed; Low; Parallel.
- **Suggested change:** one `cursorEmpty` (the fail-closed one) and the constants beside the container helpers in Items.lua, exported once; add the helper to the code-rules table.
- **Effort:** S. **Benefit:** Low to Medium. **Regression risk:** Low.

### C-M4: `tip:GetUnit()` is protected in two files and not in a third
- **Check:** Consistency. **Location:** Tooltips.lua:93-94 (direct call); Supplies.lua:162 and Training.lua:311 (`pcall(tip.GetUnit, tip)`).
- **Observation:** the same call on the same frame is treated as fallible in two places and as safe in one. No evidence was found that it raises on this client.
- **Rule:** n/a (convention). **Cost:** a reader cannot tell which treatment is the intended one.
- **Labels:** Confirmed; Low; n/a (convention).
- **Suggested change:** decide once (with the UI source or an in-game check) and use one form, through one small helper.
- **Effort:** S. **Benefit:** Low. **Regression risk:** Low.

### C-M5: Saved shapes read without a type check in display code
- **Check:** Unsafe or incomplete code. **Location:** Bags.lua:340-361 (`offlineGroups`, `pairs(slots)`), :475-477 (`footer`); Training.lua:231-262 (`Recipes` over the saved trainer lists); Chat.lua:430 (saved line colours).
- **Observation:** these readers index saved tables directly, while Items.lua (`buildIndex`, `HB.ParseItemEntry`) and ItemSync's `decode` validate each field. Not reproduced for these sites.
- **Rule:** S-9 (Recommended). **Cost:** a damaged saved file raises an error each time the window draws.
- **Labels:** Strong inference; Low; Partial.
- **Suggested change:** reuse the tolerant iteration Items.lua already has (`each`) at these sites.
- **Effort:** S. **Benefit:** Low. **Regression risk:** Low.

**Most worth doing:** C-M1 (remove or schedule the probe), C-M2 (keep the tooltip border off the game frame), C-M3 (one cursor guard).

## 6. Testing assessment

**What the tests exercise.** Each part has a behaviour test file that loads the whole addon on stubs in a real Lua 5.1 and drives events, clicks and messages. Coverage is strong where an action has a cost: test_cheapest.lua (changed slot, busy cursor, refused delete, late timers), test_vendor.lua (slot changed before its turn, sale refused, switched off mid-run), test_itemsync.lua (outsiders, members not grouped, record not asked for, malformed record from a peer, group left mid-transfer), test_trade.lua and test_supplies.lua (trade session and partner), test_flights.lua (20 tests on the timer bar), test_protocol.lua:109 (the flight message from an outsider).

**What they cannot catch.** Taint, protected-frame refusals and secret values behave only as the stubs model them. Stubs do not model the game's own code acting on a frame afterwards (C-F4). The tests check a message at arrival, not the state between arrival and a deferred action (C-F1). Own saved data is always well-formed in the item-sync tests (C-F3), and no record exceeds the transfer limit (C-F2). No test measures work per event (C-F6). The contract check covers only listed symbols (C-F5).

**Missing test per finding.**
- C-F1: in test_flights.lua or test_protocol.lua, the three scenarios of `scratch_flights.lua` (setting off, leader changed, group left, each between the message and `TAXIMAP_OPENED`), expecting no `TakeTaxiNode`.
- C-F2: a record above 128 pieces; expect one message on the sender and no repeated request in the session.
- C-F3: a malformed own record, then a request for a good one; expect the good one answered.
- C-F4: a stub popup that sets its parent to UIParent on show while the mode is on; expect it in the holder (and a stated result for combat).
- C-F5: a contract entry for `ChatTypeInfo`; the existing contract check then covers it.
- C-F6: fire `SPELLS_CHANGED` ten times in one frame; expect one list build.
- C-M1: none; remove tests/test_bags.lua:1025-1052 with the probe.

## 7. Coverage ledger

| File | Coverage | Note |
|---|---|---|
| Items.lua | read | Good shape |
| ItemSync.lua | read, traced (3 scratch runs) | C-F2, C-F3 |
| ItemOwners.lua | read | Good shape |
| Cheapest.lua | read | Good shape; C-M3 |
| Vendor.lua | read | Good shape; repair prints "repaired" without reading the result back (not reported) |
| Loot.lua | read, traced against LootFrame.lua and GroupLootFrame.xml | Good shape |
| Supplies.lua | read | Good shape; C-M3 |
| Flights.lua | read, traced (scratch run) | C-F1 |
| FlightData.lua | sampled | Generated data; header and first entries |
| Streamer.lua | read, traced against StaticPopup.lua | C-F4 |
| Tooltips.lua | read | C-M2, C-M4 |
| Chat.lua | read, traced against ChatFrameEditBox.lua | C-F5; C-M5 |
| Bags.lua | read | C-M1, C-M5 |
| Minimap.lua, MinimapMath.lua, MapButtons.lua | read | Good shape |
| DataBars.lua, Interface.lua, WorldMap.lua | read | Good shape |
| Skins.lua and Skins/*.lua (15 adapters) | read | Good shape |
| Training.lua, TrainingTab.lua | read | C-F6; C-M5 |
| Training/*.lua (9 data files) | sampled | Data; Mage.lua header and first levels |
| SpellbookPages.lua | not examined | Outside this unit; only `Add` and its `shown` gate were looked up |
| Core.lua, Style.lua | sampled | Only the functions this unit calls, as listed in section 1 |
| desk/src/HaploBoxDesk/ItemMerge.cs | read | Contract side only; not built or run |
| Tests of this unit (20 files) | sampled | Every test title; bodies of test_itemsync, test_flights, test_streamer, test_bags (probe), test_protocol:100-125 |
