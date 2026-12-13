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

### Parity list (06.2, from the Camelot source)
| Game feature | Ours |
|---|---|
| The tree at the game's node places, icons, ranks and states (CalculateVisualState, Camelot colours) | U1 |
| Edges (active, inactive, into a gate, refund-invalid) and gates (one per currency, points needed) | U1 |
| Tree headers with points spent; unspent points | U1 |
| Tooltip: name, rank, description, next rank; both entries of an open choice | U1 |
| Shift-click link; drag to the action bars (not passives) | U1 |
| Tooltip instructions and errors: refund-invalid, condition lines, edge requirements | U2 |
| Left-click buys a rank, right-click refunds (Shift clears edges); the choice flyout (SetSelection) | U2 |
| Apply with its glow and disabled reason (CanChangeTalents), Undo, the reset menu (class, spec, all) | U2 |
| The commit: in progress (dimmed, no changes), its end on the config update, failure, cast or 6 s | U2; the cast bar is the player's own |
| Primary and Secondary tabs (the second locked with one group), the other group read-only, the active label | U3 |
| Activate with its cast | after 06.1 (SetActiveSpecGroup is AllowedWhenUntainted) |
| Search: the text rules and marks, the three-name preview with its overflow, "hide passives" and "show ranks" | U3 |
| The not-on-action-bars marks | U3: "in no slot" only; the game's "on a hidden or disabled bar" reads its own bar frames, which HaploBox's bars replace |
| Inspecting another player's talents; talent links | game window only (the unit menu and links open the game's) |
| Class background art, activation animations, node sounds | game window only (D001: the art can go) |
| Loadouts, import and export, PvP talents, hero talents, the starter build | hidden on Camelot |

## Boxes
- [ ] **06.1** (product-owner) In game: run the probe command from 06.2's first unit that calls SetActiveSpecGroup from HaploBox code; report the result (manual-actions.md 06.1).
- [ ] **06.2** (agent) Talent window: the tree (nodes, edges, gates, ranks) in our look, learn and refund staged, apply and undo, spec switch as 06.1 allows. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [x] **06.3** (agent) Window look: changed by D018. The PlayerSpellsFrame spec keeps its shell and talents entries, since the talents micro button and inspect still open the game's talents page (plan §6.29); ClickBindingFrame keeps its own spec (D002).
- [ ] **06.4** (product-owner) In game: N opens ours. Learning, undo, apply and the spec switch work. No taint (manual-actions.md 06.4).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
- 2026-12-13, 1, 06.2 probe unit: the Camelot talent research and the suite comparison above (an Explore pass over Forever's source and GW2 UI, ElvUI and EllesmereUI). A temporary probe (TalentProbe.lua, /hb talentprobe: report, stage, undo, learn, spec N, clear) calls the talent functions from HaploBox code and logs the result, the casts, the config events and any blocked action, kept in talentProbeLog. It waits for the owner's run (06.1) and is removed afterwards. Tests: test_talent_probe.lua.
- 2026-12-13, 2, 06.2 unit 1: the talent window's view (OwnTalents.lua, switch owTalents, off in code). It opens from the talents key ("keys" kind, as the Integration analysis says) and draws the active spec group's tree at the game's places (the node centre formula from the Camelot pan offsets). It shows each node's state as the game decides it, the edges, the gates, the tree headers, the points left, the game's tooltips, the link and the drag. The key is ours only while PlayerUtil.CanUseClassTalents() allows the game's talents page, so the stock binding keeps its Specializations fallback; OwnWindows' bindKeys is exported as OW.BindKeys for that rebind on level, talent and spec changes. It sits beside our spellbook on the shared PlayerSpellsFrame. Tests: test_own_talents.lua (incl. the unavailable-to-available key and both windows on the shared frame).
- 2026-12-13, 3, 06.2 unit 2: staging in the talent window. Left-click buys and right-click refunds (Shift clears the edges), the choice flyout picks and clears, all through the game's AttemptConfigOperation rules. Apply follows GetConfigApplicationState and is checked again on click; it commits with CommitConfig(nil) and tracks the commit (set before the call, ended only by its own config's update or failure, the player's commit cast read through HB.Readable, or its own 6 s timer; a refused call ends it at once). Undo, and the reset menu by currency. Repaints on combat changes and the player's auras. The tooltip has the game's instructions, condition lines and edge errors. Tests: 7 more in test_own_talents.lua (C_Timer.NewTimer stub added).
- 2026-12-13, 4, 06.2 unit 3: the spec group tabs, the search and the not-on-bars marks. The view follows the selected tab; another group's tree is read-only (no changes, instructions or bar buttons), and a group with no build is dimmed. Every change now names the config it was drawn for and goes through one check (the live group is shown and its config is still that one), so a menu or flyout left from another tab or group changes nothing; tab and group changes close them. The search follows SpellSearchTextFilterMixin (exact, name or replaced name, description, related) with the game's mark atlases and tooltip lines, the three-name preview with the overflow line and the Camelot options. The bars mode marks learned, non-passive talents in no action slot (C_ActionBar.FindSpellActionButtons). Activate waits for 06.1. Tests: 5 more in test_own_talents.lua.
- 2026-12-13, 5, 06.3 done: D018 records that the PlayerSpellsFrame spec keeps its shell and talents entries (the micro button and inspect still open the game's talents page), as D013 and D016 did for CharacterFrame and CollectionsJournal; plan §6.29's PlayerSpellsFrame line and 03.5 (marked superseded) now say so. WindowLook.lua unchanged. Verified: the full suite and check.py.
