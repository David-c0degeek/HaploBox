# Code review, 2026-12-04

Whole-codebase review of the addon (all Lua files, with tests and docs checked for drift) at commit 26ff5c5. Report first; fixes land as separate reviewed changes. Claude reviewed Core, Profiles, Options, Widgets, Style, Unlock, ProfileShare, Lead, Whispers, Alerts, Death, Flights, QuestTracker, Quests, Loot and Tooltips. Codex reviewed Party, ClickCast, ClickBind, Cast, SpellMacros, Dispels, Auras, Heals, Indicators, Pets, Supplies, Nodes, Hazards, HazardData and Meters, against the exact Forever 1.60.1 client source. Findings already in docs/reviews/cleanup-audit-2026-12-03.md are not repeated.

Status: every **now** item is fixed and reviewed, in five changes after this report. The last one adds the shared helpers: HB.GroupUnits (Core team lists, group unit lookup, Profiles), HB.CleanField (focus name, quest abandon, flight messages), one S.ClassColor (Party, Options, Meters, Tooltips, Dispels), HB.ShortName (Options, Heals) and HB.secret (Tooltips, Meters). Quests checks for the team through HB.TeamMembersHere. The **later** items were then decided by the owner and done too (marked "done later"); two still want an in-game check (27, E3).

Triage: **now** = fixed in this pass, **later** = needs a design choice, saved-data care or an in-game check, **won't** = left as is, with the reason.

## Correctness

| # | Where | Problem | Fix | Triage |
|---|---|---|---|---|
| 1 | Party.lua:1368-1386, ClickCast.lua | In direct mode every roster slot is a secure row, also a member with no unit; click-casting binds it, and the game passes a nil unit on (a click could act on the current target) | Rows without a unit carry no click actions | now |
| 2 | Core.lua dropQueued | A leader change drops every queued whisper without calling its failure callback: a profile send hangs until its 15-minute timeout, a heal's "stopped" whisper is lost, a forwarded whisper vanishes silently | Call onFail for each dropped entry; drop only what was addressed to the old leader | now |
| 3 | Supplies.lua:442-453 | The trade auto-fill latch is set before trade calls and reset only on the normal path: one error stops auto-fill until /reload | Reset the latch on every exit (pcall) and stop that trade's session | now |
| 4 | Profiles.lua LAYOUT | decursePos and meterPos1-3 are not in the profile layout list: copies, export/import and shared profiles drop them, Accept deletes them | Add a position check for them; convert them in ProfileShare | now |
| 5 | Options.lua:224, 729, 999 | SetScript replaces UI.Input's own focus/text hooks: the focus edge stays lit, the search hint draws under text, Enter saves twice | HookScript | now |
| 6 | Hazards.lua:209-244 | Spell id lists go through the 200-byte string limit: a long list is cut silently, and an add also rewrites the other list | Check both lists before changing either; refuse with a message when too long | now |
| 7 | Core.lua CORE_KINDS | V is handled by the core but not listed, so a module could take it over | Add V | now |
| 8 | Core.lua stats (S) | lvl, xp, copper, free, slots and ammo accept negative, fractional or huge numbers | Same integer range check as the other fields | now |
| 9 | Core.lua HB.ShortName | Returns gsub's count as a second value | Wrap in parentheses | now |
| 10 | Core.lua /hb leader | Accepts an NPC or pet target | Player targets only, cleaned name | now |
| 11 | Core.lua SetTeamFromGroup | Builds its own team message without the size and name checks | Use the shared checkTeam | now |
| 12 | Lead.lua BumpLeaderEpoch | max(have, now) can keep the same epoch in one second, so a late handover can win the tie | max(have + 1, now) | now |
| 13 | Lead.lua UNIT_NAME_UPDATE | Every name update of any unit rebuilds the secure buttons through its own timer | Group units only, one coalesced timer (skipping unchanged attributes: later) | now |
| 14 | Loot.lua onRoster | lootKeptKey survives the end of the group | Reset it | now |
| 15 | Alerts.lua:91 | An unknown E code prints the sender's raw text in the leader's chat | Ignore unknown codes | now |
| 16 | Quests.lua:74-89 | Abandon changes the selected quest and never restores it | Save and restore the selection | now |
| 17 | Indicators.lua:63, Heals.lua:292, Auras.lua:19, 34-37 | Possibly secret values compared before the secret check; an aura result indexed outside its protected read | Check secret first; read inside pcall like Pets.lua | now |
| 18 | Meters.lua:230 | A failed paint hides rows but keeps the old death footer | Reset the footer too | now |
| 19 | Nodes.lua:592-599 | An approximate node upgraded to exact keeps its approximate coordinates | Take the exact coordinates with the source; keep exact ones on a later approximate report | now |
| 20 | Profiles.lua use() | A profile switch caused by a teammate's message closes unlock mode | Hold the switch while unlock mode is open, as in combat | done later (owner: wait): an automatic switch waits while unlock mode is open and is looked at again when it closes; the player's own pick switches at once |
| 21 | Profiles.lua Rename/Delete | The profile-share undo backup is not re-keyed | Re-key on rename, drop on delete | done later: the undo record follows a rename (stale records under the new name dropped) and forgets a deleted profile |
| 22 | Core.lua autoLeaveWithLeader | Acts on a roster that is not readable yet (Unknown name, party to raid) | Skip while GroupStatus is uncertain | now |
| 23 | Core.lua myRealm | Read once at file load; before login it can be nil and fall back to a hyphenated realm name | Resolve on first use after login | done later: the game's normalized realm name is kept once readable; before that the plain name without spaces or hyphens stands in |
| 24 | Core.lua pendingTeam | A later offer replaces the waiting one, so Accept may take the last arrival | Tie Accept to the offer shown | done later (owner: first offer stays): another leader's offer is ignored with a chat line while one waits; the popup answers only the offer it shows |
| 25 | Widgets.lua UI.Ask | A new question silently cancels the one on screen (leader offer vs profile offer) | Queue questions | done later: questions wait in line; the same id takes its place |
| 26 | Lead.lua handCrown | Party lead is not passed while a name reads Unknown, with no retry and no hint | Retry a few times, then print the hint | done later (a follow-up change) |
| 27 | Quests.lua:239 | QuestLogPushQuest() without the index | Pass the index | done later: pushed by the quest's log index, looked up when it is shared; in-game check open |
| 28 | Unlock.lua grid | Grid built once; stale after a resolution or UI scale change | Rebuild on open when the size changed | done later (a follow-up change) |

## Duplication

| # | Copies | Survivor | Triage |
|---|---|---|---|
| D1 | Group member loops: Core (teamMembersInGroup, teamMembersInRaid, TeamMembersHere), Profiles present(), Quests teamInGroup, Party unitForName, Cast partyToken, Lead units/crownToken | HB.GroupUnit plus one team-members helper with scope and online options | now for Core, Profiles, Quests; done later for Party, Cast and Lead through HB.PartyUnits / HB.GroupUnit, same tokens and order |
| D2 | Class colours: Options classText, Party classColor, Style S.ClassColor | S.ClassColor with Party's fallback chain | now |
| D3 | Short names: Options short, Heals | HB.ShortName | now |
| D4 | secret: Tooltips local, Meters wrapper | HB.secret | now |
| D5 | Pipe stripping: Quests clean, Flights, Core clean | one HB.CleanField | now |
| D6 | Combat-deferral flags in Profiles, ProfileShare, Core, Unlock | one HB.AfterCombat(key, fn) | done later for the team and profile offers; Profiles' waiting (shown in the settings), Lead's sequence-checked crown and the event-driven redraws stay |
| D7 | Outside-click closing in Widgets and Options | UI.CloseOnOutsideClick | done later (a follow-up change) |
| D8 | CHOICES in Core repeats the items' choices; module choices are not checked on import | build allowed values from items | done later: HB.RegisterChoices from module and settings-window items; every choice key checked, also on import; preset lists with a range (trade reserve, decurse square size) keep other whole numbers in range |
| D9 | Dispels computes the cure plan twice per update | reuse the first | now |

## Dead code and stale text

| # | What | Triage |
|---|---|---|
| X1 | Core baseNameUpdate (always nil), unneeded groupUnit forward declaration, ffaGroupSize name | now |
| X2 | Exports used only inside their file: HB.SendArea, HB.SCALE_MIN/MAX, HB.wasLeaderPresent, HB.ResolveRoleControls, HB.SendAbandon, HB.OnQuestAbandon, HB.OnAbandonResult, HB.ShareQuest, HB.SetFFA, S.BAR | now: make local or remove, after checking none is a documented macro or slash contract |
| X2b | HB.OptionsSelect | won't: kept as a public macro alias (cleanup audits of 2026-12-02 and 2026-12-03) |
| X3 | Lead.lua NaN check on an integer capture | now |
| X4 | Profiles numeric branch never used | now |
| X5 | Legacy layout-share undo (uiBackup, ShareUndo, shareNewest, shareLastId) | done later (owner: remove): removed at load, code gone |
| X6 | Stale comments: Core protocol table (N, I, whisper kinds), Lead header ("someone outside the team"), Lead help ("Shift-drag"), Quests header (B results), Options header (settings per account, cycle), Core leader-change comment | now |
| X7 | Options "nodes" page special case | won't: deliberate and tested (Gathering is off by default; /hb options nodes then opens Parts on or off, where it can be switched on) |
| X8 | ClickBind replaces the button's hover scripts | now: hook instead |

## Efficiency

| # | What | Triage |
|---|---|---|
| E1 | Death.lua polls 10 times a second, leader check first | now: cheap check first |
| E2 | Profiles and Options refresh the settings views on every roster, connection and name event | done later: one coalesced redraw per burst (Options events and Profiles checks share it); ClickCast redraws only when a change waited for combat |
| E3 | Tooltips restyle up to three times per show | done later: each hook does its own part (background, lines); in-game check open |

## Runtime checks for the owner (not defects yet)

- The Felhunter cure after the pet dies and is revived (UNIT_FLAGS is not watched by Dispels).
- Whether Forever's UnitGetIncomingHeals exists and returns secret values (README says it is missing).
- A direct-mode row for an absent member: what a click did before fix 1.
