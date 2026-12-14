# Own Windows Plan

## Collaboration model

| Field | Value |
|---|---|
| Mode | `coordinated` |
| Primary owner | Claude Code (driver), paired with Codex (navigator) |
| Coordinator | same as Primary owner |
| Resume safety | required |
| Parallel branches | `no` |
| Notes | Pair session anchored at D:/repos/HaploBox-dev (review snapshot on). Remote: origin (github.com/David-c0degeek/HaploBox). Owner granted commit and push on branch all-in-one throughout these sessions (2026-12-02). The owner is product-owner for in-game checks and merges. |

Mode rules: see the skill. `coordinated` because in-game verification and merging are owner actions in `manual-actions.md`.

### Parallel work tracker

n/a (Mode is `coordinated`).

| Subject | Owner | Branch | Dependencies | Conflict-risk files | Status | Handoff notes |
|---|---|---|---|---|---|---|
| | | | | | | |

### Checkpoint gate

> A box is not truly done until the work can be resumed by someone else.
> A single checkpoint may cover several related boxes.

Before considering a box done:

- Update the box, subject Progress log, §5 tracker, and any affected §4
  decisions / lessons / manual actions.
- Run the relevant verification command from the §2 Verification-commands
  table, or record the exact blocker and reproduction command.
- **Behaviour verification:** for a box that changes runtime behaviour, exercise
  the changed flow end-to-end and record observed-vs-expected output in the
  Progress log — a green build/test exit code alone does not close it. A
  command-level gate can pass while the behaviour is wrong (a service that
  listens but isn't ready, a grader that never ran); drive the flow, don't just
  compile it.
- **Doc-currency:** if the box changed behaviour, architecture, commands, usage,
  configuration, setup, troubleshooting, or developer workflow, update every doc
  that depends on it in the *same* checkpoint — user- and developer-facing alike
  (see §6.16 for the full scope) — or record in the Progress log that none
  applied and why.
- **Reuse and orphan check:** before adding a helper, search the repo for one
  that already does the job and extend it; when something is removed or
  renamed, search for what lost its last user (callers, tests, stubs, docs,
  settings) and remove it in the same checkpoint; state both searches in the
  Progress log and in the review request (docs/code-rules.md).
- **Lint clean:** the Lint/format command passes with zero warnings.
- Commit the coherent checkpoint and push the branch. If the repo has no
  remote, record that once in the Collaboration model Notes and treat the
  local commit as the checkpoint.
- Adopting this plan does not grant commit or push permission: checkpoint
  commits and pushes need an explicit grant that names the covered actions, or
  a per-action approval where the host or user requires one.
- Never rewrite pushed checkpoint history — no force-push, rebase, or reset
  of checkpoint commits.
- Keep commit messages, branch names, and PR titles/descriptions
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/ownwindows/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 9 of the roadmap in docs/roadmap.md: Own windows. The game's windows are replaced by HaploBox's own windows, all of them in the end (owner, 2026-12-12, roadmap P030). They are built with HaploBox's kits and look; the game's art inside them (parchment, talent tree pictures) may go. Until a window is replaced, its Window look skin stays; when HaploBox's own window takes over, the skin of that window (or of that page) is removed by the retirement rule (§6.29).

**Entry gate.** Nothing past subject 00 starts until:
- the Window look plan has closed, or the owner deferred its open boxes;
- the owner has confirmed the order and the keep-skinned list (manual-actions.md 00.9);
- every open refactor backlog item is done or deferred (P018).

**Subjects** (§3; the owner's answer in 00.9 may cut or reorder them):
1. Own window part and takeover (01), proven on the clock and the add-on list.
2. Character window information tabs (02).
3. Spellbook (03).
4. Gear tab, inspect and socketing (04).
5. Mounts, pets and toys (05).
6. Talents (06).
7. NPC windows (07).
8. Small windows (08).
9. Social windows (09).
10. The windows left (10).

**Out of scope** (D002, keep skinned or leave alone):
- click bindings, transmogrify, tabard, petition and guild registrar;
- communities, the raid tab, the group finder and Who, guild control;
- the world map, settings, help, professions and customer orders, the legacy system;
- achievements, and the auction house (TSM).
- Any copy of EllesmereUI's or another all-rights-reserved addon's code.

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| The takeover leaves the game's window half open (PM-1) | The game's window opens beside ours, panels are pushed aside, Esc takes two presses | One method per opening kind, proven by an in-game probe (01.1, 01.2) before any window is built on it; one helper; tests per kind |
| Combat (PM-2) | "Interface action blocked", or the window will not open in combat | No secure child in a window shown in combat; a secure layer of its own; a decision per window on combat; harness tests with lockdown; owner check in combat |
| A feature on the game's window vanishes (PM-3) | Training page, click binding, Train all, auto gossip, TSM screens gone | Integration analysis per window lists every HaploBox part and installed addon; each moved, kept or yielded to; a test per feature |
| A rare case cannot be done (PM-4) | A quest or a purchase cannot be finished | A "game window" button and Shift on every own window; a parity list per window |
| The plan stalls part way (PM-5) | Two looks to maintain, old skin specs left | The owner confirms the order; keep-skinned windows by decision; the skin removed in the same change |

Rollback: every own window has its own switch. Switching it off gives the game's window back after /reload. That window comes back with its Window look skin while the skin still exists; after the skin has been retired (§6.29), it comes back in the stock look. The part's switch removes all of it. main keeps the last merge until the owner merges again.

---

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order (P030), rules, notes, decisions, lessons, backlog |
| docs/code-rules.md | Shared helpers (HB.Unlock.Window, HB.UI, HB.Style, HB.Kit, HB.WindowSkin), review checklist |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| docs/plans/ownwindows/research.md | Subject 00 findings: every window with size, verdict, game functions, restrictions and dependents; kits; HaploBox parts that touch each window |
| docs/plans/ownwindows/pre-mortem.md | PM-1..PM-5 for this plan, each with Plan refs |
| docs/plans/windowlook/ (plan, research, pre-mortem) | The skins that stay until a window is replaced; PM-1..PM-5 of that plan |
| Unlock.lua, Widgets.lua, Style.lua, UnitKit.lua, Bags.lua, Cast.lua, SpellbookPages.lua, ClickBind.lua, TrainingTab.lua, SpellMacros.lua, Vendor.lua, Gossip.lua, Loot.lua, WindowLook.lua, WindowSkin.lua | Existing code the subjects extend or move (research §2) |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: every window, its functions and events |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build | n/a | WoW addon: no build step; the game loads the Lua files |
| Test | `python tests/run.py` | Lint (luacheck, 0 warnings), syntax, bindings, Blizzard contracts and the behaviour harness; baseline 1753/1753 at f1e80a0 (00.3) |
| Lint/format | run inside the Test command (luacheck) | 0 warnings |
| Contracts (local) | run inside the Test command (`check.main([])`) | Every tag a contract, every contract well formed; no comparison with the game's source |
| Contracts (source) | `python tests/blizzard/check.py --ui D:/repos/HaploBox-refs/clones/wow-ui-source-forever` | Separate check: every game name an own window reads is compared with the Forever UI source |
| In game | owner checks in manual-actions.md | Takeover, combat behaviour, taint |

---

## 3. Subject file index

Order confirmed by the owner (manual-actions.md 00.9, 2026-12-12). Spellbook and character come early because the owner named them after the Window look check.

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/ownwindows/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/ownwindows/01-own-window-part.md` | Own window part and takeover; clock; add-on list; tree list | 00 |
| 02 | `docs/plans/ownwindows/02-character-info.md` | Character window: reputation, skills, currency, PvP, statistics | 01 |
| 03 | `docs/plans/ownwindows/03-spellbook.md` | Spellbook; secure action layer | 01 |
| 04 | `docs/plans/ownwindows/04-character-gear.md` | Gear tab, inspect, socketing; model and item slot kits | 02, 03 |
| 05 | `docs/plans/ownwindows/05-collections.md` | Collections: mounts, pets, toys | 03, 04 |
| 06 | `docs/plans/ownwindows/06-talents.md` | Talents | 03 |
| 07 | `docs/plans/ownwindows/07-npc-windows.md` | Trainer, NPC dialog, merchant, loot | 01, 04 |
| 08 | `docs/plans/ownwindows/08-small-windows.md` | Macros, item text, dressing room, game menu | 01, 04 |
| 09 | `docs/plans/ownwindows/09-social.md` | Guild bank, guild view, friends, calendar, channels | 01, 04 |
| 10 | `docs/plans/ownwindows/10-later-windows.md` | Heirlooms, appearances, mail, trade, stable, flights, quest log | 05, 07 |

---

## 4. Decision log

> Plan-local decisions. A decision durable beyond this disposable plan also graduates to docs/roadmap.md's decisions, cited in the Refs column.

| ID | Date | Title | Decision | Rationale | Refs |
|---|---|---|---|---|---|
| D001 | 2026-12-12 | Own windows replace skins | Every game window is replaced by HaploBox's own window in the end; the game's art may go; a window keeps its Window look skin until its own window ships, and the skin goes in the same change, by the retirement rule (§6.29) | Owner: "I want to go full in HaploBox. all in. Parchment / Talent tree pictures can go. we might add our own art later." | roadmap P030 |
| D002 | 2026-12-12 | Keep skinned (owner confirmed 00.9) | Stay skinned or untouched for this plan: click bindings, transmogrify, tabard, petition, guild registrar, communities, the raid tab, the group finder and Who, guild control, the world map, settings, help, professions and customer orders, the legacy system, achievements, the auction house | Research §1: restricted or secure core actions, a public API every addon uses (settings), widgets addons cannot build (help), a map ecosystem (world map), TSM owns the auction house; on Forever the achievement window opens Legacy Challenges | research §1 |
| D004 | 2026-12-12 | Friends window | On the owner's client the game takes the SocialUI path (`C_SocialUI.IsSystemEnabled()` true); subject 09 replaces that path. When the game selects the original FriendsFrame instead (SocialUI disabled or SocialUIFrame missing: SocialUIControl.lua:9, Camelot/FriendsFrame.lua:1264), FriendsFrame and its Window look skin stay as they are | Owner's in-game check 00.10 | manual-actions.md 00.10 |
| D005 | 2026-12-12 | Entry gate passed | The Window look plan's open in-game checks and hindsight verdicts are deferred (WindowLook-Plan.md D006); the order is confirmed (00.9); no open refactor backlog item for the agent (R006 deferred) | Owner: "yes" | WindowLook-Plan.md D006 |
| D006 | 2026-12-12 | Takeover method per opening kind | Proven by the probe: for a key, an override binding to our window, set out of combat (in and out of combat); for a game event (gossip, quest), unregistering the game frame's events; for the interaction manager (merchant), RegisterPlayerInteraction with our frame. Not proven, so each needs its own in-game proof before a window relies on it (01.3, 01.7): our handler on the game's other entry points (the micro buttons, the minimap clock, the game menu's Add-ons button); ending the game's interaction when our merchant-kind frame hides (required: the probe's session stayed open after Esc). An entry path not redirected, or not redirectable in combat, opens the game's stock window as it does today, and it stays open. HideUIPanel from OnShow is only a candidate takeover for such a path out of combat, proven in game like the others before use. Never Hide or park a game panel | Owner's probe runs 01.2: Hide and parking left the panel slot taken, HideUIPanel did nothing in combat, unregister, register and the key override behaved as above; no HaploBox ADDON_ACTION_BLOCKED or ADDON_ACTION_FORBIDDEN was observed and Logs/taint.log was unchanged | 01-own-window-part.md "Probe result" |
| D007 | 2026-12-12 | Each takeover kind ships with its first window | The part (01.3) holds only the takeover kinds a shipped window uses: the plain frame with the clock (01.5), the UI panel with the add-on list (01.6), override key bindings with the character window (02.1), the event takeover with the NPC dialog (07.2, D020) and the interaction manager with the trainer (07.1, amended by D019; the merchant reuses it in 07.3) | No unwired surface (code rules: wire or delete); each kind is tested and checked in game with a real window | Codex design review of 01.3 |
| D008 | 2026-12-12 | The tree list scrolls by wheel and bar only | No keyboard scrolling in UI.TreeList: a frame that takes keyboard input also takes the movement keys, and the game's in-game add-on list has no keyboard scrolling either | Keeps movement keys working while a window is open; parity with the game's list | 01.4; Codex design review of 01.4 and 01.6 |
| D009 | 2026-12-12 | One editor owns the add-on changes | The game keeps add-on changes pending until SaveAddOns and its list resets them in its OnHide. Ours applies changes live and keeps a log: Okay saves once, every other close resets; when a redirect closes the game's list while ours is open, the log is played again; choosing the game's list (Shift, Game window, combat, a panel that stays shown) closes ours as a Cancel first, so the game's list starts from the saved state. Loading an add-on is not logged | A second opener (game menu, performance warning) must not drop unsaved changes, and only one window may edit at a time | Codex CHALLENGE on the 01.4 and 01.6 plan |
| D010 | 2026-12-12 | The character window's gear page stays the game's until 04 | C (TOGGLECHARACTER0), the character button and the gear page keep opening the game's window until subject 04 builds the gear tab; only the pages built so far (reputation first) are taken over, by their key bindings and the game's tabs. Ours has a "Character" tab that opens the game's gear page. 02.6's "C opens ours on every tab" applies once 04 is done | C is the most used way in; a gear page of ours with only a button would be a step back | Codex design review of 02.1 and 02.2 |
| D011 | 2026-12-12 | Our spellbook casts in combat as set before combat | A spell shown when combat starts can be cast from our book in combat; page, tab, search, rank and layout changes, dragging the window and placing it wait for the end of combat, and the book closes and opens in combat only through its secure buttons (close, key toggle). The game's book casts with C_SpellBook.CastSpellBookItem, which add-ons may not call, so ours casts through secure buttons, which cannot change in combat | The owner first chose view only, then chose casting once told that the game's book casts in combat | Owner, 2026-12-12; Codex CHALLENGE on the 03.1 plan (frozen geometry) |
| D012 | 2026-12-12 | Keep our own spellbook; no combat paging for now | Our spellbook stays, with the page frozen in combat as D011. Paging and tab changes in combat (GW2 UI's way: a secure button per spell on every page, built ahead, pages switched by restricted code) are not built; revisit only if the owner's 03.6 check shows a need. Skinning the game's book instead (ElvUI's and EllesmereUI's way) is not taken | Compared with ElvUI and EllesmereUI (skin the game's book) and GW2 UI (replaces it): a replacement needs about what we built; combat paging adds prepared rows, secure navigation and alignment tests for little gain beside action bars; skinning keeps the mixed look D001 replaces | Owner, 2026-12-12 ("agreed", to the recommendation to keep the book as it is, made after Codex's and Claude's comparison) |
| D013 | 2026-12-12 | HaploBox never opens or closes the game's character window | Our character window opens only from its key bindings, HaploBox's own "Character window" binding and its own tabs. The game's window (C, its tabs, the micro button, the backpack's currencies, the minimap durability click, which is removed) stays the game's; ours closes when it shows, and our key overrides step aside while it shows, so its own bindings run. Shift with our key runs the game's binding through an override to the command. Ours has no gear tab and no Game window button until 04 builds the gear page; it shows only the tabs switched on. This replaces D006's HideUIPanel takeover and D010's Character tab for this window | The owner's taint.log: ToggleCharacter and HideUIPanel from add-on code run CharacterFrame's OnShow and OnHide tainted, which taints the PlayerFrame bar text and micro button state, so even the C key's openings were tainted later and a secret value compare was blocked. A secure click on the micro button was not taken: unproven (SecureTemplates' click action can refuse a delegate) | Owner's check 2026-12-12 (taint.log); Codex design review (two challenges: every key path without a game opener, the stale key in combat) |
| D014 | 2026-12-13 | No right-click use on our gear page | Our gear slots do not use the equipped item on a right click (the game's UseInventoryItem, protected). Gear is used from the action bars. So the character window holds no secure buttons and stays free in combat (opens, closes, changes tab and moves) | A secure button per slot would make the window behave like the spellbook in combat (D011): tabs and dragging wait for combat's end | Owner, 2026-12-13 (chose "Leave it out", the recommended option) |
| D015 | 2026-12-13 | Inspect: a request takeover, Shift only | The inspect window is taken by the request it answers: a post-hook on InspectFrame_Show takes the request the game just sent and unregisters InspectFrame's INSPECT_READY for it, so the game's frame never shows; Shift or the switch off registers it again. The "panel" takeover cannot be used (HideUIPanel runs InspectFrame's OnHide, which clears the inspect data) and no key opens it. Ours has no Game window button: calling InspectFrame_Show from add-on code would set InspectFrame.unit tainted. Ours clears the inspect data on close only while it owns the newest request, so a Shift handoff keeps the newer data | The Camelot inspect source (Blizzard_InspectUI.lua); D006's event unregister on a game frame and a post-hook | Codex design review of 04.4 (one challenge: request ownership on close) |
| D016 | 2026-12-13 | Collections: our keys only, the game's journal stays whole | Our collections window opens only from the collections key bindings (TOGGLECOLLECTIONS opens the page ours showed last and closes it again; TOGGLECOLLECTIONSMOUNTJOURNAL opens mounts; the pets and toys keys come with their pages) and its own tabs, as D013's character window. HaploBox never opens or closes CollectionsJournal; the micro button and the game's other ways in keep the game's window, ours closes when it shows and our keys step aside. A key press still bound to ours while the game's shows (a change in combat waits for its end) does nothing, for every "keys" window. So the CollectionsJournal Window look spec stays whole (05.5 changed): the game's window still shows every page | Blizzard_Collections' CollectionsJournal_OnShow and OnHide run UpdateMicroButtons and the micro button alerts, the CharacterFrame taint route of D013 | Codex design review of 05.1 (one challenge: a stale key in combat opening ours over the game's journal; the Shift fallback described exactly) |
| D017 | 2026-12-13 | Toys: used out of combat only, the page free in combat | The toys page uses an owned toy through a secure button (UseToy is protected) on a SecureLayer overlay: the collections window is not put under a secure layer, so the mounts and pets pages keep working in combat (opening on the page a key names, repainting). The game hides the overlay as combat starts (a state handler, however late the event comes; until its next update a secure OnClick guard refuses every click in combat) and it shows again after combat only once every button is set and placed for what the window shows then; the overlay is made out of combat, so a toys page first shown in combat is a grid to look at until combat ends. In combat the toys page shows, pages, searches and filters, links and sets favourites, but does not use toys (05.4 changed: paging works in combat too) | PM-2 (a secure child makes its window protected; each window with secure actions records what combat does) | Codex design review of 05.4 (one challenge: hide the overlay in restricted code, not on the event; build it after combat when first shown in combat; no button before its attributes and place are current) |
| D018 | 2026-12-13 | Talents: our key only, the game's talents page stays whole | Our talent window opens only from the talents key (TOGGLETALENTS, while PlayerUtil.CanUseClassTalents allows the game's page) under the "keys" rules of D013 and D016. The talents micro button (PlayerSpellsUtil.ToggleClassTalentOrSpecFrame) and inspect's talents (ClassTalentsFrame in inspect mode) still open the game's PlayerSpellsFrame on its talents page. So the PlayerSpellsFrame Window look spec keeps its shell and its talents page entries (06.3 changed); only the SpellBookFrame entries went, in 03 | Opening or closing PlayerSpellsFrame from add-on code takes the D013 taint route (UIPanel show and hide, micro button state); §6.29 keeps a spec while a regular path opens its frame | Codex design review of 06.3 |
| D019 | 2026-12-13 | Trainer: the interaction kind, installed for the session | Our trainer window takes both of Camelot's routes to ClassTrainerFrame: it is registered with the interaction manager for the trainer type (RegisterPlayerInteraction, replacing the game's entry) and the internal TRAINER_SHOW route is dropped (GameEvent.UnregisterInternalEvent). Both happen at login or reload only, while the switch is on, and serve the whole session, so the switch applies after a /reload both ways and a live game session is never taken. Closing ours ends the session with CloseTrainer; TRAINER_CLOSED and the manager's hide close ours. No Shift and no Game window button. The interaction kind ships with the trainer, not the merchant (D007 amended). The ClassTrainerFrame Window look spec retires (§6.29): no regular path opens that frame while ours is on | Both originals are locals of Blizzard code and cannot be put back; re-registering the game's frame from add-on code would show a UI panel tainted (the D013 route). Codex's design review: a live setting check would leave a session with no trainer until reload | Codex design review of 07.1 |
| D020 | 2026-12-13 | NPC dialog: the event kind, live, and one answer per GOSSIP_SHOW | GossipFrame shows through CustomGossipFrameManager's own GOSSIP_SHOW and GOSSIP_CLOSED, and QuestFrame registers its quest events in its OnLoad. While our dialog is switched on, those events are unregistered from the game's frames and ours answers them. The switch applies at once both ways (RegisterEvent restores the route), waiting while a game dialog (GossipFrame, QuestFrame or a texture kit's custom frame) is open. Closing ours ends the talk (CloseGossip or CloseQuest) unless the game ended it, and a continuing GOSSIP_CLOSED keeps ours for the quest step. GOSSIP_SHOW is answered once, through Core's claim path: Quests.lua's pick-up and hand-in, then Gossip.lua's automatic choice, then our dialog (the game's single-option rule, else ours opens). Texture-kit gossip (the guide, Torghast) shows its gossip data in ours, without the custom controls. No Shift and no Game window button | Handing a passed event to the game's frame from addon code would run it tainted; the claim path stops a double selection or a reopened consumed session (Codex's design review) | Codex design review of 07.2 |
| D021 | 2026-12-13 | Window look drops every parchment | Every parchment a skinned game window kept goes: the letters' stationery, the charter's and registrar's backgrounds, the achievement category parchment, the socketing parchment edge and the quest parchment in the quest log popup and the map's quest details. The text on them takes the game's own light "Stone" colours (GetMaterialTextColors) and gets its own colours back with the window. Quest text is shared with the game's NPC quest window, so it is lit only while it renders in a skinned log window, and the colours QuestInfo_Display would give come back when an unskinned window renders it or the window loses our look. The player's quest text contrast setting is never changed | Owner, after the in-game check of the Window look: "drop the parchment. all windows that have parchment - drop it." Codex's design review: the contrast setting stays the player's, and a same-material move to an unskinned renderer must not keep our colours | Codex design review of the parchment unit |
| D022 | 2026-12-13 | The macro window stays the game's | 08.1 is not built: the macro window stays the game's, in the Window look (option b of manual-actions.md 08.1q). Its Window look spec stays and no §6.29 retirement applies | Owner: "b even though i really want full haplobox native". Our own window could take shift-clicked spells and items only after the game had tried its own targets (chat line, stack split, mount links), per the research in 08's Integration analysis | manual-actions.md 08.1q |
| D003 | 2026-12-12 | Takeover proven first | No window is built on an opening kind (Toggle function, game event, interaction manager) until the in-game probe (01.2) has picked a takeover method for that kind. A kind with no safe method keeps its windows as the game's (skinned) until a later decision | PM-1, PM-2 | pre-mortem.md |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/ownwindows/00-tooling-research-and-readiness.md` | DONE | agent: 9; product-owner: 2 | yes |
| [ ] | 01 | `docs/plans/ownwindows/01-own-window-part.md` | IN PROGRESS (01.1, 01.2, 01.4, 01.5, 01.6 and the takeover parts of 01.3 done; the owner's in-game check 01.7 open) | agent: 5; product-owner: 2 | yes |
| [ ] | 02 | `docs/plans/ownwindows/02-character-info.md` | IN PROGRESS (02.1 to 02.5 and Hindsight done; 02.6 owner check) | agent: 5; product-owner: 1 | yes |
| [ ] | 03 | `docs/plans/ownwindows/03-spellbook.md` | IN PROGRESS (03.1 to 03.5 and Hindsight done; 03.6 owner check) | agent: 5; product-owner: 1 | yes |
| [ ] | 04 | `docs/plans/ownwindows/04-character-gear.md` | IN PROGRESS (04.1 to 04.4 done; 04.5 socketing next) | agent: 5; product-owner: 1 | yes |
| [ ] | 05 | `docs/plans/ownwindows/05-collections.md` | IN PROGRESS (05.1 to 05.5 and Hindsight done; 05.6 owner check) | agent: 5; product-owner: 1 | yes |
| [ ] | 06 | `docs/plans/ownwindows/06-talents.md` | IN PROGRESS (probe out, 06.1 owner run open; 06.2 units 1 to 3, the view, staging, tabs and search, done; 06.3 done (D018); Activate after 06.1) | agent: 2; product-owner: 2 | yes |
| [ ] | 07 | `docs/plans/ownwindows/07-npc-windows.md` | IN PROGRESS (07.1 to 07.4 and Hindsight done; 07.5 owner check) | agent: 4; product-owner: 1 | yes |
| [ ] | 08 | `docs/plans/ownwindows/08-small-windows.md` | IN PROGRESS (08.2 and 08.3 done; 08.1 abandoned, D022; 08.4 next) | agent: 4; product-owner: 1 | yes |
| [ ] | 09 | `docs/plans/ownwindows/09-social.md` | IN PROGRESS (09.1 to 09.5 and Hindsight done; 09.6 owner check) | agent: 5; product-owner: 1 | yes |
| [ ] | 10 | `docs/plans/ownwindows/10-later-windows.md` | IN PROGRESS (10.5 and 10.6's flight list done; 10.2 and 10.3 wait for the 10.1 probes, 10.4 for 10.1b, the quest log list for the owner's 10.6q) | agent: 5; product-owner: 2 | yes |

---

## 6. Cross-cutting principles

> These apply to every subject file. Violations are blockers, not nits.
> 1-11 are **trimmable defaults distilled from prior runs** — keep, cut, or
> trim each to what actually bites this plan. 12-17 are **structural** — the
> Checkpoint gate and §7 depend on them; keep them. Lift any others from
> `AGENTS.md` / `CLAUDE.md`. Principles 2-4 are **C#/.NET-specific** —
> drop them for a non-.NET plan. When cutting a principle, strike it
> (`~~...~~`) instead of deleting it so the numbering — and every `§6.x`
> reference in this file — stays stable. Never renumber.

1. KISS · YAGNI · CLEAN · SOLID · DRY (in that order when conflicting).
2. ~~*(C#, Desk)* One class per file for new Desk code.~~ (no Desk work planned)
3. ~~*(C#, Desk)* Nullable reference types stay as the project has them.~~ (no Desk work planned)
4. ~~*(.NET, Desk)* No new build warnings.~~ (no Desk work planned; if a subject touches desk/, desk/test.ps1 still runs)
5. **Keep code modular and locally understandable.** Prefer small, cohesive modules with explicit boundaries. Split files before they become catch-all dumping grounds; split methods when branching, nesting, or mixed responsibilities make them hard to scan. If a file or method has to be large, record why and pin the coordinated behaviour with tests.
6. **Cyclomatic complexity stays low.** Branch-heavy methods are blockers unless the branching is inherent to the domain and covered by focused tests. Prefer guard clauses, extracted decision helpers, table-driven cases, or explicit strategy objects over deep `if`/`else`, nested `switch`, or boolean-flag flows. If the repo has a cyclomatic-complexity threshold, meet it; otherwise treat double-digit complexity in a method as design pressure to simplify.
7. **Spec at the contract level, not the SDK level.** State requirements as testable contracts on observable behaviour. Do not prescribe SDK call shapes — that's the implementer's choice. (Lesson from messaging plan: the spec said "one `SendAsync` per message" and the SB SDK couldn't honour the per-message error semantics implied. Three Decision-log amendments resulted. State *what* must be true, not *how* to call.)
8. **Coverage % is a smell-detector, not a goal.** A test exists to pin observable behaviour, not to chase a number. If you can't articulate "this test prevents future-X bug", delete it. Coverage gate failures should provoke "why is this code path untested?" — not "let's write a test that touches it". Architecture tests pin contracts; coverage gates flag gaps. Don't conflate them.
9. **Every plan box has an owner and a stable ID.** Owner from the §5 enum; ID `<subject-id>.<box-number>`. See §5.
10. **Lessons land in `docs/plans/ownwindows/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game loads D:/repos/HaploBox (main) through a junction; before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release. A game window stays the game's (with its skin while that exists) until its own window is switched on; code defaults are off, and the owner's PC has every new window switched on.
20. **Learn from the best, licence-clean.** EllesmereUI, Questie and QuestieDB are ideas only. Syndicator and LegacyTracker source is never opened. A reference addon's code is read only after its licence is checked (00.6).
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); verify every API on the forever UI source or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/ownwindows/pre-mortem.md; every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row, lasting decisions and lessons, refactor-backlog items, change-log row.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change.
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md). A restricted game call runs only straight from our own button's OnClick.
27. **Take over, never redefine.** No game global (function or frame) is redefined or set to nil; game code and other addons keep calling them. Our window comes in through hooksecurefunc, HookScript, game events or our own key bindings, through one helper per opening kind (01.3). The game's frames keep their globals and their state; HaploBox state lives in its own tables.
28. **Parity or a way out.** Each own window does what the game's did, by a parity list from the game's source, or names what is "game window only"; the "game window" button and Shift open the game's own window for that one time.
29. **When a skin retires.** A Window look spec (WindowLook.lua) goes only when no regular path opens its game frame any more; the "game window" button and Shift do not count. The rules:
    - **Shared shells.** A frame that serves several pages keeps its shell parts (edge, title, close, its side tabs) until its last page is replaced. These are CharacterFrame, CollectionsJournal and PlayerSpellsFrame. The entries for a replaced page's own controls go with that page.
    - **Yielding windows.** A window that yields to another addon keeps its spec (the merchant and mail windows yield to TSM).
    - **After retirement.** Switching an own window off gives the stock game window.
    - **Per frame:**
      - CharacterFrame keeps its whole spec: the micro button (and C while the gear tab is off) still opens the game's character window, with its tabs (D013).
      - InspectFrame retires with 04.4, ItemSocketingFrame with 04.5.
      - CollectionsJournal keeps its whole spec: the micro button still opens the game's journal on every page (D016), as CharacterFrame's.
      - PlayerSpellsFrame lost its SpellBookFrame entries in 03 and keeps its shell and talents entries: the micro button and inspect still open the game's talents page (D018).
      - The quest and gossip specs retire with 07.2, ClassTrainerFrame with 07.1, the loot window's with 07.4.
      - WorldMapFrame and TaxiFrame keep their specs, because 10.6 adds panels beside those maps and does not replace them.
      - ClickBindingFrame keeps its spec (D002).

---

## 7. Gate review (run last; tick everything)

> Run only when §5 is fully ticked. §7 is the engineering gate the agent
> ticks; §8 is human acceptance that follows it.
>
> A row that records a number is derived after the last change to its inputs.
> A row that asserts a process was followed is checked against the artefacts
> that would show it.

- [ ] All §5 subjects done (or explicitly `ABANDONED` with a §4 row)
- [ ] Subject 00 completed, or explicitly waived/abandoned with a §4 row
- [ ] Build command from the §2 Verification-commands table passes with 0 errors and 0 new warnings
- [ ] Test command from the §2 Verification-commands table passes; coverage gate met if the repo enforces one
- [ ] Behaviour verification done for every box that changed runtime behaviour — the changed flow was exercised end-to-end with observed-vs-expected output recorded, not closed on a green build/test exit code alone (see the Checkpoint gate)
- [ ] Remaining §2 Verification-commands rows (lint/format, plan-specific gates) pass or are recorded `n/a`
- [ ] §1 Risks-and-rollback table reviewed; rollback steps still accurate for what actually shipped
- [ ] Cross-cutting principles from §6 reviewed; any plan-specific architecture tests/rules hold
- [ ] Every implementation subject recorded an `## Integration analysis`; no unjustified duplication or new parallel code where an existing surface fit (see §6.17)
- [ ] New public surface added by this plan is wired to a non-test caller, or is explicitly disclosed as library-only/unwired (in the docs or a §4 decision) — no undisclosed dead surface shipped (see §6.17 "Wire or delete")
- [ ] Every non-abandoned subject has a recorded Captain Hindsight checkpoint with verdict `CLOSE`
- [ ] Every ticked box has a Progress-log entry and is covered by a pushed checkpoint commit
- [ ] Durable architecture decisions promoted to the project's decision log / ADR file (see §4 ADR promotion)
- [ ] Documentation-impact review done for every shipped box — user- and developer-facing docs updated to match shipped behaviour (see §6.16 for scope), or recorded `n/a` with a one-line reason
- [ ] Current plan/integration branch is pushed (or the no-remote note from the Checkpoint gate applies); `git status --short` has no uncommitted plan/code changes except explicitly deferred or ignored artefacts
- [ ] If Collaboration mode is `parallel`, the Parallel work tracker has no stale active owners, unmerged subject branches, or unresolved handoff notes
- [ ] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/ownwindows/`, the plan filename `OwnWindows-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [ ] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/ownwindows/`, `OwnWindows-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [ ] Branch names and public PR titles/descriptions are plan-agnostic if used
- [ ] `docs/plans/ownwindows/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [ ] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [ ] `docs/plans/ownwindows/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [ ] If docs/plans/ownwindows/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [ ] The Window look plan closed (or its open boxes deferred by the owner) and the owner answered 00.9 before subject 01 started.
- [ ] Every open refactor backlog item done, or deferred by the owner with a reason, before subject 01 started (P018).
- [ ] Every own window can be switched off, and tests/test_cold_load.lua covers it (a window that is off makes no frame, hook, script, event, binding or registry call); with it off, the game's window is back after /reload: skinned while its spec exists, stock once the spec has retired (§6.29).
- [ ] No game global is redefined or set to nil; every takeover goes through the one helper per opening kind (§6.27).
- [ ] Every own window has the "game window" button and Shift path, and its README lists what is "game window only" (PM-4).
- [ ] No Window look spec, entry, contract path or test is left for a game frame or page that no regular path opens any more, and none was removed while a path still opens it (§6.29, PM-5).
- [ ] Every game name read is pinned in tests/blizzard/contracts.json and `python tests/blizzard/check.py` passes on the Forever UI source.
- [ ] No taint: manual-actions.md G.1 done.
- [ ] No code copied from EllesmereUI or any other all-rights-reserved addon (§6.20).
- [ ] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression (manual-actions.md G.2).
- [ ] Branch `all-in-one` merged to main only by the owner's decision (manual-actions.md G.3).
- [ ] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [ ] No compatibility path left: grep the addon for migrations, old-format readers and "older build" tolerance; zero hits after triage.
- [ ] Plan handed to reviewer for §8 sign-off

---

---

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| | | | |

---

## Appendix: Captain Hindsight Prompt

> This appendix is embedded so copied plans are self-standing and do not depend
> on machine-local prompt files.

```text
You are now Captain Hindsight.

Review the completed subject, phase, box, or major plan section with hindsight.
Assume the work is already done, then identify what is clearer now than it was
before the work started.

Check specifically for:
- Scope drift or missed requirements.
- Spec deviations that need a Decision-log row (and whether the decision is
  durable enough to promote to the project's ADR / decision log).
- Lessons that should be recorded before context is lost.
- Tests that pin implementation details instead of observable behavior.
- Complexity, duplication, brittle design, or awkward naming that should be fixed now.
- Behaviour closed on a green build alone: a box marked done on a passing build/test exit code without the changed flow exercised end-to-end (observed-vs-expected output).
- Reuse missed or vision drift: new parallel code where existing code should have been extended, or a change that drifts from the project vision/ADRs (cross-check the subject's Integration analysis).
- Human-owned actions that need to be mirrored or resolved.
- Docs that drifted from shipped behaviour — user- and developer-facing alike (README, usage/HOWTO guides, CHANGELOG, API/command/config reference, architecture/onboarding docs, troubleshooting, examples, wiki, prompt/skill docs).
- If docs/plans/ownwindows/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
- Takeover: no game global redefined or set to nil; the game's window never shows beside ours; our window works in combat as its decision says; every HaploBox feature that lived on the game's window still works.
- Modularity: the module can be switched off and then registers no events, hooks, frames, comm kinds or slash words; no module hard-requires another.
- Licence and clean room: no code copied from all-rights-reserved addons; no Syndicator or LegacyTracker source opened.
- Plan references that leaked into shipped code, tests, comments, identifiers,
  commit messages, branch names, PR titles, or PR descriptions.

Before returning a verdict, confirm the claimed verification against the
artefacts: rerun the relevant verification command or cite its recorded output.
Cite recorded output only when it postdates the last change to its inputs;
otherwise rerun the command.

Return exactly these sections:

1. Keep: what was correct and should remain.
2. Fix before closing: concrete issues, missing tests, spec drift, plan hygiene, or design problems — cite the file, test, or commit for each item.
3. Record: decisions or lessons that must be added to the plan files.
4. Risk: anything still uncertain after verification.
5. Verdict: CLOSE or DO NOT CLOSE.

If the verdict is DO NOT CLOSE, list the smallest concrete actions needed before
the work can be closed.
```
