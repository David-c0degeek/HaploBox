# 07 - NPC windows: trainer, gossip and quest dialog, merchant, loot

## Goal
HaploBox's own windows for talking to NPCs:
- the trainer;
- one NPC dialog for gossip and quests;
- the merchant;
- the loot window.

## Integration analysis
- **Opening:** these open from game events and the interaction manager (research §2), not from Toggle functions.
- **Globals stay alive:** the game's frames keep their globals, because ContainerFrame.lua reads MerchantFrame and others.
- **HaploBox parts:**
  - Vendor.lua: sell, repair, Train all.
  - Gossip.lua: auto choices.
  - Loot.lua: faster loot, loot prompts.
  - QuestWindows / WindowLook: the quest windows' skin.
  - Questing parts that read the gossip and the quest dialog: search at start.
- **Other addons:** TSM's vendoring screen attaches to MerchantFrame (TSM stays: roadmap), and Questie marks the gossip. Ours yields, or carries the feature (PM-3).
- **Risks:** PM-1, PM-3, PM-4.

## Boxes
- [ ] **07.1** (agent) Trainer window: the list, filters, cost, learn, Train all (from Vendor.lua). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.2** (agent) NPC dialog, with the part's event takeover (D007: the game frame's events unregistered): gossip text and options, available and active quests, quest detail, progress and reward (every reward kind in QuestInfo.lua, or "game window only"), accept, complete, choose; Gossip.lua's auto choices on it. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.3** (agent) Merchant window, with the part's interaction-manager takeover (D007; closing it ends the game's interaction, D006): pages, buy, stack buy, alternate costs with the game's confirm, buyback, repair (guild too), sell junk; Vendor.lua's sell and repair on it; yields while TSM's vendoring screen is on. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.4** (agent) Loot window: slots, loot, bind-on-pickup confirm, its own place; Loot.lua's faster loot and prompts work with it. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.5** (product-owner) In game: trainers, quest givers, vendors and loot all open ours. Quests with reward choices, vendors with special costs, and TSM still work. Closing our merchant window ends the vendor session (a right-click on an item no longer sells). No taint (manual-actions.md 07.5).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
