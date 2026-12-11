# 03 - Load-On-Demand Windows

## Goal
Windows that load later, skinned when their addon loads: PlayerSpellsFrame (spellbook, talents), CollectionsJournal, ProfessionsFrame (with InspectRecipeFrame and ProfessionsCustomerOrdersFrame), ClassTrainerFrame, MacroFrame, InspectFrame, TimeManagerFrame, ClickBindingFrame, ItemSocketingFrame, the transmog and item upgrade windows (00.10: the owner found such NPCs on Forever), and the item interaction and scrapping windows only if a check in game finds them (research §1: probably dead content). AuctionHouseFrame only while it is the window shown: in TSM's own mode TSM hides it and it is left alone; in TSM's "Blizzard UI" mode it is skinned (D002).

## Integration analysis
Seeds (research §1, §3): the load-on-demand table from 01; SpellbookPages, TrainingTab, ClickBind and SpellMacros hook or anchor the spells window (our edge must not overlap the spell pages); Vendor's Train all button sits on the trainer; Collections spell buttons are secure (never touched), and CollectionsJournal itself answers IsProtected() true (00.10): it is skinned only out of combat and nothing of ours is created on it in combat. PlayerSpellsFrame can load on a keybind in combat: skin after combat.

## Boxes
- [ ] **03.1** (agent) Ask the owner to run `/dump PlayerSpellsFrame:IsProtected()` (open the spellbook first) before it is skinned, and whether the item interaction and scrapping windows exist on Forever. Each window on its addon's load, with spec and contracts; tests per group, the in-combat load included.
- [ ] **03.2** (agent) README and code-rules updated.
- [ ] **03.3** (product-owner) In game: each window looks right, the spells window opened by keybind in combat works; no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
