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
- 2026-12-11, 1, 03.1 03.2 (part): the system group gains MacroFrame (Blizzard_MacroUI: its panel buttons, both top tabs, the text and icon-list scroll bars), TimeManagerFrame (Blizzard_TimeManager: the alarm drop-downs and message box) and ClickBindingFrame (Blizzard_ClickBindingUI: buttons, mouseover-cast drop-down, scroll bar); a new trainers group (windowLookProfessions, off by default) with ClassTrainerFrame (Blizzard_TrainerUI: Train, filter drop-down, scroll bar; the vendor part's Train all button untouched). Each is skinned when its addon loads, after combat when it loads in combat, and stays in the game's look when its group was switched off before combat ended. Portraits stay as they are (05.2's portrait part is still open). No WindowSkin change. Tests: test_window_look +3 (the three system windows on their loads; the trainers group default, switch and isolation; the trainer in combat, with the switch-off case). Contract window-look pins the windows, their named buttons and the scroll and tab templates. Owner PC: windowLookProfessions on.
- 2026-12-11, 2, 03.1 03.2 (part): a new inspect and item windows group (windowLookCharacter, off by default) with InspectFrame (Blizzard_InspectUI, camelot file: its visible ModeTabs side tabs and InspectPaperDollFrame.ViewButton; the hidden bottom tabs are not listed), ItemSocketingFrame (Blizzard_ItemSocketingUI: SocketingContainer.ApplySocketsButton, the description scroll bar; parchment and sockets stay) and ItemUpgradeFrame (Blizzard_ItemUpgradeUI: Upgrade button, ItemInfo.Dropdown; its panels and effects stay). The character window joins this group in subject 04. Transmog is left for the collections part (a large custom window). Tests: test_window_look +2 (group default, all three on load with a control each, switch off; inspect loaded in combat). Contract window-look pins the windows, the mode side tab template and InspectFrameMixin:SetSelectedModeTabByID. Owner PC: windowLookCharacter on.
