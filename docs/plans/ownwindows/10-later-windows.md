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
- [ ] **10.1** (product-owner) In game: the probes for heirlooms and mail attach (manual-actions.md 10.1).
- [ ] **10.2** (agent) Heirlooms and appearances tabs in our collections window; the CollectionsJournal spec retires (plan §6.29). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.3** (agent) Mail window: inbox, open all, take, return, delete, COD, send with attachments; yields while TSM's mailing screen is on. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.4** (agent) Trade window. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.5** (agent) Pet stable (hunters). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.6** (agent) Flight list beside the flight map; quest log list as our own panel. Both maps stay the game's, so WorldMapFrame and TaxiFrame keep their specs whole (plan §6.29). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **10.7** (product-owner) In game: each window opens as ours and works; TSM's mail still works. No taint (manual-actions.md 10.7).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
