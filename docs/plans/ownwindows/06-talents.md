# 06 - Talents

## Goal
HaploBox's own talent window: the talent tree drawn in the HaploBox look, without the game's tree pictures (P030), with learning, the staged changes and the spec switch.

## Integration analysis
- **Game functions:** C_Traits and CommitConfig are free. SetActiveSpecGroup is AllowedWhenUntainted and needs the probe (06.1). The SwitchToLoadout calls are avoided.
- **The game's window:** it shares PlayerSpellsFrame with the spellbook (subject 03).
- **Risks:** PM-2, PM-4.
- **Camelot source (2026-12-13):**
  - Blizzard_PlayerSpells loads PlayerSpellsFrame.TalentsFrame on ClassTalentsFrameTemplate: the shared ClassTalents/Blizzard_ClassTalentsFrame.lua, then the Camelot overrides, on Blizzard_SharedTalentUI's TalentFrameBaseMixin. There is no Blizzard_TalentUI.
  - TOGGLETALENTS and the talent micro button call PlayerSpellsUtil.ToggleClassTalentOrSpecFrame / TogglePlayerSpellsFrame.
  - On Camelot the tab strip is hidden, so talents and the spellbook act as two windows of different sizes.
- **Tree and API:**
  - The tree is free-placed C_Traits nodes (posX, posY, visibleEdges, gates) of the active combat config (C_SpecializationInfo.GetCombatConfigIDForSpecGroup), with three tree headers and the points spent per tree (GetGroupDisplayInfoByTreeID, GetGroupCurrencyInfo).
  - Purchases are staged (PurchaseRank, RefundRank, SetSelection, CascadeRepurchaseRanks), undone with RollbackConfig and reset per tree (ResetTreeByCurrency, ResetTree).
  - The commit is C_ClassTalents.CommitConfig(LoadSystem:GetSelectionID()). It has a cast bar, ended by UNIT_SPELLCAST_SUCCEEDED, and is gated by C_ClassTalents.CanChangeTalents.
  - The Primary and Secondary spec tabs and the Activate button call C_SpecializationInfo.SetActiveSpecGroup.
  - Not on Camelot: loadouts (LoadSystem hidden), PvP talents, the spec selection tab, hero talents and glyphs (the spellbook).
  - The generated docs mark none of the calls above protected: SecretArguments AllowedWhenUntainted only. Only the SwitchTo* calls carry HasRestrictions.
- **How the suites do it (lesson L3; ideas only):**
  - GW2 UI replaces the talent window on Forever: a classic three-tree grid with node positions snapped into tiers and columns, and arrows. It calls C_Traits.PurchaseRank, RefundRank, CommitConfig and RollbackConfig directly, switches specs with SetActiveSpecGroup, builds and refreshes only out of combat, and opens through an override binding to a secure click.
  - ElvUI only skins the game's frame.
  - EllesmereUI skins it and offers an optional replacement: a vanilla-style window with one tab per tree, plain buttons staging PurchaseRank, Learn through C_ClassTalents.CommitConfig with a saved config ID (never the active one or the starter build), RollbackConfig on close, and an insecure window opened by an override binding, in combat too.
  - Our way (D001: replace): an own window opened by the TOGGLETALENTS key (the "keys" rules, as D013 and D016), the tree drawn from the nodes' own positions in the HaploBox look, plain buttons (no secure child, so the window stays free in combat), staging, Apply, Undo and the reset menu, and the spec switch as 06.1 allows. The talents micro button keeps the game's window.
  - The probe (TalentProbe.lua, /hb talentprobe) answers what the docs cannot: whether the client lets HaploBox code stage, commit and switch spec groups, in and out of combat.

## Boxes
- [ ] **06.1** (product-owner) In game: run the probe command from 06.2's first unit that calls SetActiveSpecGroup from HaploBox code; report the result (manual-actions.md 06.1).
- [ ] **06.2** (agent) Talent window: the tree (nodes, edges, gates, ranks) in our look, learn and refund staged, apply and undo, spec switch as 06.1 allows. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **06.3** (agent) Window look: the PlayerSpellsFrame spec retires with its contract paths and tests (plan §6.29); ClickBindingFrame keeps its own spec (D002).
- [ ] **06.4** (product-owner) In game: N opens ours. Learning, undo, apply and the spec switch work. No taint (manual-actions.md 06.4).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-13, 1, 06.2 probe unit: the Camelot talent research and the suite comparison above (an Explore pass over Forever's source and GW2 UI, ElvUI and EllesmereUI). A temporary probe (TalentProbe.lua, /hb talentprobe: report, stage, undo, learn, spec N, clear) calls the talent functions from HaploBox code and logs the result, the casts, the config events and any blocked action, kept in talentProbeLog. It waits for the owner's run (06.1) and is removed afterwards. Tests: test_talent_probe.lua.
