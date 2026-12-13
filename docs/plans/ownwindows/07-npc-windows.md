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
- **Trainer (07.1):** Camelot opens ClassTrainerFrame from the interaction manager's entry (the bootstrap's RegisterPlayerInteraction) and from TRAINER_SHOW through Blizzard_Game's internal routing (GameEvent.HandleTrainerShow). Its OnHide calls CloseTrainer, so hiding the game's frame for ours would end the session: the panel kind cannot be used. The new "interaction" kind in OwnWindows.lua takes both routes at login (D019). The list, rows, selection, Train and the filter menu follow Blizzard_TrainerUI.lua; the profession question uses HB.UI.Ask; the list uses HB.UI.TreeList; money uses HB.FormatMoney. Vendor.lua's Train all moves to one helper both buttons use (unit 2).
- **Risks:** PM-1, PM-3, PM-4.

## Boxes
- [x] **07.1** (agent) Trainer window: the list, filters, cost, learn, Train all (from Vendor.lua). For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.2** (agent) NPC dialog, with the part's event takeover (D007: the game frame's events unregistered): gossip text and options, available and active quests, quest detail, progress and reward (every reward kind in QuestInfo.lua, or "game window only"), accept, complete, choose; Gossip.lua's auto choices on it. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.3** (agent) Merchant window, with the interaction kind from 07.1 (D007, D019; closing it ends the game's interaction, D006): pages, buy, stack buy, alternate costs with the game's confirm, buyback, repair (guild too), sell junk; Vendor.lua's sell and repair on it; yields while TSM's vendoring screen is on. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.4** (agent) Loot window: slots, loot, bind-on-pickup confirm, its own place; Loot.lua's faster loot and prompts work with it. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **07.5** (product-owner) In game: trainers, quest givers, vendors and loot all open ours. Quests with reward choices, vendors with special costs, and TSM still work. Closing our merchant window ends the vendor session (a right-click on an item no longer sells). No taint (manual-actions.md 07.5).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-13, 1: 07.1 unit 1. The "interaction" takeover kind in OwnWindows.lua (D019) and OwnTrainer.lua, HaploBox's trainer window: the trainer's or pet's name, money or training points, the rank bar, the step entry, categories (collapsible) or the plain list in the game's order, each entry's icon, name, rank, requirements and cost with the game's colours and tooltip, the nearest learnable entry chosen on opening, Train with the game's rules (the profession slot check and its tooltip; a profession asks first through HB.UI.Ask and buys only the entry asked about while the trainer is open), and the game's filter and Categorize menu. Parity from Blizzard_TrainerUI.lua: everything built except the portrait and the gamepad footer and navigation (game window only, README); Train all follows in unit 2 with the retired Window look spec. Verified: tests/test_own_trainer.lua (13 tests: the routes at login only, both opening paths, every closing path with one CloseTrainer, the switch both ways mid-session, list order and categories, rows, selection and Train, the profession question (bought only for the same entry, still learnable), filters, a pet trainer, the layout under the filter button and rank bar, the step entry and rank bar); full suite 2070 of 2070, lint 0 warnings, touch points pinned. Reuse search: HB.UI.Ask, HB.UI.TreeList, HB.UI.ShowMenu, HB.FormatMoney. In game: 07.5.
- 2026-12-13, 2: 07.1 unit 2, 07.1 done. Train all in our trainer window: Vendor.lua's helper is shared as HB.Vendor.TrainAll() and HB.Vendor.TrainAllOn() (the vendor part on and its switch on; code-rules row), shown beside Train at each paint and checked again at the click. The stock button on the game's window stays for the game's window (switch off, after a reload; PM-3: Train all moved, a test each). The ClassTrainerFrame Window look spec retired (§6.29): its spec and registry rows, its two tests (the group's default, switch and isolation test now runs on ProfessionsFrame; load-in-combat stays covered by the generic tests), and ClassTrainerFrame in the window-look contract (MagicButtonTemplate stays for the collections buttons). The group is now "Window look: professions" (same setting key); README updated. Verified: test_own_trainer 15 tests, test_window_look; full suite 2071 of 2071, lint 0 warnings; touch points unchanged. Orphan search: ClassTrainerFrame, ClassTrainerTrainButton, Blizzard_TrainerUI, MagicButtonTemplate, "trainers group", "trainers and professions"; only the stock Train all hook (Vendor.lua, its contract trainer-window and test) and the own-trainer comments remain, by design.
