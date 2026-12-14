# 10 - Later windows: heirlooms, appearances, mail, trade, stable, flights, quest log

## Goal
The remaining windows with a "replace later" verdict:
- heirlooms and appearances in the collections window;
- mail and trade;
- the pet stable;
- a flight list beside the flight map;
- the quest log list.

## Integration analysis
- **Probes first:** CreateHeirloom and UpgradeHeirloom from addon code; bag right-click attaching to mail while the game's SendMailFrame is hidden.
- **TSM:** TSM's mailing screen attaches to MailFrame, and ours yields to it (PM-3).
- **Restricted calls:** the trade money calls run only from our own OnClick.
- **Risks:** PM-1, PM-2, PM-3, PM-4.

## Boxes
- [ ] **10.1** (product-owner) In game: the probes for heirlooms and mail attach (manual-actions.md 10.1), and the trade window probe (manual-actions.md 10.1b): whether HaploBox's own clicks can set trade money and accept.
- [ ] **10.2** (agent) Heirlooms and appearances tabs in our collections window; the CollectionsJournal spec stays whole while the micro button opens the game's journal (D016, plan §6.29). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; every game name it reads pinned in contracts.json.
- [ ] **10.3** (agent) Mail window: inbox, open all, take, return, delete, COD, send with attachments; yields while TSM's mailing screen is on. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.4** (agent) Trade window. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [x] **10.5** (agent) Pet stable (hunters). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.6** (agent) Flight list beside the flight map; quest log list as our own panel. Both maps stay the game's, so WorldMapFrame and TaxiFrame keep their specs whole (plan §6.29). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.7** (product-owner) In game: each window opens as ours and works; TSM's mail still works. No taint (manual-actions.md 10.7).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-14, 1, 10.4 probe: before building the trade window (Codex design challenge), a temporary probe, TradeProbe.lua (/hb tradeprobe, off unless switched on): from its own window's clicks it sets the trade's money through HB.UI.Ask's money question (click and Enter), calls AcceptTrade and CancelTradeAccept, and has an overlay button (HB.SecureLayer.Overlay); it logs each call, the trade a frame later and the trade events. Its buttons act only in an open trade while the probe is armed; the money question and each delayed reading belong to the trade they were made in, and the question goes when that trade closes or the probe is cleared. The design waiting for the result: an "event" window routing TRADE_SHOW, TRADE_UPDATE and the two trade popups' events away from TradeFrame; Supplies and Bags following the trade window showing; Supplies' conjure buttons on an overlay; the TradeFrame skin retired. Owner run: manual-actions.md 10.1b. Tests: test_trade_probe.lua (8).
- 2026-12-14, 2, 10.5: HaploBox's own pet stable (OwnStable.lua, switch owStable, off in code). Forever loads Blizzard_StableUI's Camelot files (PetStableFrame: the current pet and two stabled slots), not the Standard stable. An "event" window routing PET_STABLE_SHOW and PET_STABLE_CLOSED away from PetStableFrame. Parity built: the pet's name, level, family and loyalty; its model in its own scene (cleared when the pet has no readable model); the experience bar below the top level; happiness with the diet tooltip; the three slots (locked past the slots bought, or when the count cannot be read; a held pet is dropped only on an open slot, the current pet's always), select, drag and cursor swaps, the swap's destination staged before the call and shown once it holds the pet; buying a slot through a question bound to the visit, slot count and price, checked again with the money before BuyStableSlot, gone when the stable closes; the player's money. Game window only (README): the portrait, the background art, the model's turn and zoom buttons, the gamepad layout. The PetStableFrame Window look spec retired with its contract name and test entry. Tests: test_own_stable.lua (13). Owner check in 10.7 with the hunter.
