# Screen Info Plan

> **Closed 2026-12-22 (owner).** This plan is a record and no longer tracks work. Its open boxes, owner checks and gate moved to docs/plans/Roundoff-Plan.md; docs/plans/roundoff/carried-over.md says where each one went. Unticked boxes here stay unticked.

> **Disposable.** This plan and its `docs/plans/archive/screeninfo/` folder are deleted or archived by the owner after §8 sign-off. Shipped code, comments, tests, identifiers and commit messages never reference them (§6.11). Committed while live so it is resume-safe.
>
> Location note: the plan lives in `docs/plans/` (program rule, roadmap) instead of the template's `tasks/`.
>
> Terms, placeholder rules and box/slice/checkpoint definitions: c0degeek `plan-from-template` skill.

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
  plan-agnostic: no box IDs, decision IDs, plan filenames, `docs/plans/archive/screeninfo/`,
  or `slice`/`slices` (see §6.11). Repo commit style still applies.

Checkpoint names should describe durable project work, not plan administration.
Example commit message shape: `Add provider retry policy tests`, not
`Complete 03.2`.

---

## 1. Subject

Plan 6 of the roadmap in docs/roadmap.md: Screen info. HaploBox draws the main window's screen furniture in its own look: a square minimap with clock, zone and system buttons, the collected addon buttons, an info bar and XP/reputation bars, and the chat; it takes over the useful part of Leatrix Plus and the small part of Leatrix Maps. Owner choices, 2026-12-07 (D001): Leatrix Plus "useful subset", then uninstall it; Leatrix Maps "small part, keep Maps"; chat "look + tools"; R006 "defer again".

In scope, in build order:
1. Main-window minimap (01): square minimap, clock top left, zone name top centre, system buttons down its right side, tracking, calendar and mail; the game's minimap decorations put away while on (roadmap note "Main-window minimap", owner 2026-12-02).
2. Minimap button collection (02): addon minimap buttons collected into one flyout, with pinning, out of combat (MBB, EllesmereUI flyout ideas).
3. Info bar and data bars (03): an info bar under the minimap (bag slots, gold, durability, fps, latency, coordinates) and XP and reputation bars.
4. Chat (04): a HaploBox chat look in the style of EllesmereUI chat (ideas only), copyable and searchable history, no fade, no sticky channels, hidden chat buttons, editbox placement; the game's chat frames stay the data plane.
5. Automation (05): sell junk, repair (guild funds first when allowed), accept a summon out of combat, no loot warnings, a "train all" button at trainers.
6. Interface and system (06): one Edit Mode layout on every toon, hide red error text, tooltip anchor, flight timer bar, max camera zoom; then the owner uninstalls Leatrix Plus.
7. World map (07): player and cursor coordinates, no fade while moving, a movable and scalable map; Leatrix Maps stays for its map data.

8. Gatherer map (08): on a gatherer's follower window, a see-through full-screen minimap with the team's gathering pins, always on or toggled by a key, never on the main window (roadmap note; owner 2026-12-07, D005).

Out of scope: Leatrix Plus' cosmetic and media features (media player, info cards, dressup, player chain, mute lists); Leatrix Maps' map data (unexplored areas, points of interest, dungeon maps); anything that acts on more than one toon from one click (docs/compliance.md).

### Risks and rollback

| Risk | Impact | Mitigation / rollback |
|---|---|---|
| Restyling the minimap or hiding its cluster taints or breaks the game's minimap tools | Tracking, mail or encounter tools stop working; blocked actions | Restyle the real Minimap (no copy), put decorations away with the D009-style park (P021), out of combat; part off gives the game's back |
| Collecting other addons' minimap buttons breaks their clicks or positions | Addon buttons stop working or jump | Reparent into a HaploBox holder out of combat, keep their scripts; an ignore list; collection is its own switch |
| Chat changes taint whispers or the secure chat plane | Blocked actions, lost messages, broken links | Blizzard's chat frames stay the data plane (EllesmereUI's rule): skin and filters only, no FCF_* hooks, no closing or selecting windows from Lua |
| Automation acts when the player did not want it | Sold items, gold spent, summons accepted | Every feature its own switch; a modifier key skips it; sell only grey items not on a keep list; nothing in combat (docs/compliance.md) |
| One Edit Mode layout on every toon overwrites a toon's own layout | Lost frame placement | Only a layout the owner names, applied by name; off by default |

Rollback: every feature is its own switchable part; switching it off and /reload gives the game's frame back; main keeps the last merge until the owner merges again; Leatrix Plus stays installed until the owner switches it off after the 06 check.

---

## 2. Authoritative inputs

| Source | Contribution |
|---|---|
| docs/roadmap.md | Program file: plan order, rules, notes (main-window minimap, multibox visuals), decisions P001-P023, lessons, backlog |
| docs/code-rules.md | Shared helpers, review checklist; updated when a helper is added or removed |
| docs/design-notes.md (S-1..S-8), docs/compliance.md | Forever API standard, one-click rule |
| D:/repos/HaploBox-refs/index/families/mbb.md, leatrix-plus.md, leatrix-maps.md; index/ellesmereui/ui.md (EllesmereUIMinimap, EllesmereUIChat, EllesmereUIDataBars) | What each reference does, its licence and the parts named in scope |
| D:/repos/HaploBox-refs/clones/wow-ui-source-forever | Blizzard UI source for Forever: Minimap and MinimapCluster, chat frames, tooltips, Edit Mode, world map, merchant, trainer, taxi |
| docs/plans/archive/screeninfo/research.md | Subject 00 findings with file:line evidence |
| Nodes.lua, Flights.lua, Death.lua, Quests.lua, Loot.lua, Meters.lua (IsMainWindow) | Existing code the subjects extend (research §2) |
| docs/plans/archive/screeninfo/pre-mortem.md | PM-* predictions and their guardrails |
| Addon Lua files (Core, Unlock, Profiles, Style, Widgets, UnitKit, Bags, Items, Loot, Quests, Options) | Existing code |

### Verification commands

| Purpose | Command | Notes |
|---|---|---|
| Build (addon) | `python tests/run.py` (compile step) | Lua 5.1 syntax of every TOC file |
| Test (addon) | `python tests/run.py` | 1160/1160 at 0925bce |
| Lint/format (addon) | `python tests/run.py` (stage 0: luacheck, `.luacheckrc`) | zero warnings |
| Build and test (Desk) | `desk/test.ps1` | only if a subject touches desk/ |
| Plan-specific gate | Owner checks in game (minimap, chat, automation, taint) | manual-actions.md |

---

## 3. Subject file index

| # | File | Subject | Depends on |
|---|---|---|---|
| 00 | `docs/plans/archive/screeninfo/00-tooling-research-and-readiness.md` | Tooling research and readiness | — |
| 01 | `docs/plans/archive/screeninfo/01-minimap.md` | Main-window minimap | 00 |
| 02 | `docs/plans/archive/screeninfo/02-minimap-buttons.md` | Minimap button collection | 01 |
| 03 | `docs/plans/archive/screeninfo/03-info-and-data-bars.md` | Info bar and data bars | 01 |
| 04 | `docs/plans/archive/screeninfo/04-chat.md` | Chat look and tools | 00 |
| 05 | `docs/plans/archive/screeninfo/05-automation.md` | Vendor, summon, loot and trainer automation | 00 |
| 06 | `docs/plans/archive/screeninfo/06-interface-and-system.md` | Interface and system options; Leatrix Plus retired | 05 |
| 07 | `docs/plans/archive/screeninfo/07-world-map.md` | World map: coordinates, no fade, move and scale | 00 |
| 08 | `docs/plans/archive/screeninfo/08-gatherer-map.md` | Gatherer map: see-through full-screen minimap on follower windows | 01 |
| 09 | `docs/plans/archive/screeninfo/09-buffs.md` | Player buffs beside the minimap (HaploBox's own display) | 01 |

---

## 4. Decision log

| ID | Date | Title | Decision | Rationale | Refs (box IDs / files / ADR#) |
|---|---|---|---|---|---|
| D001 | 2026-12-07 | Scope | Leatrix Plus: the useful subset (sell junk, repair, accept summon, no loot warnings (bind-on-pickup loot and roll prompts confirmed after the click; sell and mail prompts keep asking; D004), train all, one Edit Mode layout on every toon, hide error text, tooltip anchor, flight timer bar, max camera zoom), then uninstall it; Leatrix Maps: coordinates, no map fade, movable and scalable map, Leatrix Maps stays; chat: HaploBox look plus tools | Owner answers at the plan start ("Useful subset", "Small part, keep Maps", "Chat look + tools") | §1 |
| D002 | 2026-12-07 | Backlog before features | The only open backlog item, R006 (Desk DX12 recovery, in test with the owner), is deferred again; it waits on the owner's live swaps, not on code | Owner: "Defer again" (P018) | roadmap R006 |
| D003 | 2026-12-07 | Work branch | Branch all-in-one in D:/repos/HaploBox-dev; main updated only on the owner's word | Same as earlier plans | §6.19 |
| D004 | 2026-12-07 | Loot prompts | One switch (off by default) confirms the two loot prompts the client has: LOOT_BIND (bind-on-pickup loot, `ConfirmLootSlot`) and CONFIRM_LOOT_ROLL (`ConfirmLootRoll`), each only for the slot or roll this toon's own loot click, key or roll click started (a stale or unrelated prompt is left to the player); Shift held skips it. The sell and mail prompts are not bind-on-pickup prompts (CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL ends a trade window, CONFIRM_MAIL_ITEM_UNREFUNDABLE ends a refund; GameDialogDefs.lua:2213-2219, :2802-2812): the owner kept them asking (05.0, 2026-12-07: "Loot and rolls only"), so they are out of scope. docs/compliance.md records it with 05 | Owner: "Confirm all" at 00.8, asked with a wrong description of the sell and mail prompts (Codex #521); single-client, so the one-click rule does not apply | 05.2, docs/compliance.md |
| D005 | 2026-12-07 | Gatherer map in scope | Build the gatherers' see-through full-screen minimap from the roadmap note as subject 08 | Owner: "Build it" at 00.8 | §1, 08 |
| D006 | 2026-12-07 | Minimap method | Minimap moved into a HaploBox holder; MinimapCluster kept but alpha 0 and mouse off (an Edit Mode system, never hidden); textures hidden, never their parents; own clock and zone text; the game's tracking, calendar and mail widgets re-anchored; square mask re-applied after the game's `UpdateMinimapConfig`; `GetMinimapShape` answers "SQUARE" while the part is on; everything out of combat with an after-combat queue | research §4-5 (EllesmereUI's model, Leatrix's widget reuse) | 01, 08, Nodes.lua |
| D012 | 2026-12-07 | Minimap frame parked, not alpha 0 | D006's "MinimapCluster alpha 0 and mouse off" became: the cluster is parked (P021, `Kit.ParkBlizzard`) after the Minimap and the game's tracking, calendar, mail and addon-compartment buttons are moved into the HaploBox frame; the compass textures alone get alpha 0. Moves wait for `Kit.WhenSafe` (combat and Edit Mode); the mask is re-applied at once | A frame at alpha 0 still takes the mouse, and the cluster's children (zone button, clock, zoom area) would block clicks where the game's minimap was; parking takes them all off screen with their events kept | 01.1, Minimap.lua |
| D021 | 2026-12-08 | Adopt InFlight's flight times | InFlight (MIT) ships times its users measured; FlightData.lua carries them (whole flight, start to end, without speed bonuses), used after this account's own time of the exact route and before the leg estimate; Frequent Flier applied as InFlight does. Rule: a reference whose licence permits is adopted; otherwise recreated our own way | Owner 2026-12-08 "go"; Codex #584/#585 | 06 |
| D013 | 2026-12-07 | System buttons are secure clicks of the game's buttons | 01.2's "the game's own micro buttons re-anchored" became: one HaploBox SecureActionButton per micro button the game offers (`type` "click", `clickbutton` the game's button), in a column beside the minimap; the game's micro menu (MicroMenuContainer, an Edit Mode frame) is parked while they are on; the game's MicroMenu itself is never moved by HaploBox | Moving MicroMenu means writing its layout fields from addon code, and its vehicle and Edit Mode paths (`OverrideMicroMenuPosition`, `ResetMicroMenuPosition` -> `EditModeManagerFrame:UpdateSystem`) would then read them; a secure click runs the game's own button with no HaploBox code in between, and the vehicle path (ActionBars' `keepMicroMenu`) is untouched | 01.2, PM-4, Minimap.lua |
| D014 | 2026-12-07 | System buttons by "/click", in a strip; the owner's look | Owner check 01.3: the secure "click" action did nothing on the game's micro buttons (SecureTemplates.lua:557-563 refuses a delegate with access constraints). The buttons now carry `type` "macro" with `macrotext` "/click <the game's button>" (EllesmereUI's idea, EUI_Minimap_Lifecycle.lua:227-330); HaploBox's own white icons (Media/system-*.tga, drawn for HaploBox) in a dark strip inside the frame's right edge; tracking, calendar and addon compartment outside the left edge; mail in the map's corner; white clock; coordinates at the bottom (one `Kit.PlayerMapPosition` shared with Nodes); help off by default | The owner's picture (EllesmereUI's minimap); no HaploBox code opens a panel; the game's art for the micro buttons is coloured and the character button has none | 01.2, 01.3, Minimap.lua, UnitKit.lua |
| D015 | 2026-12-07 | Buffs beside the minimap: HaploBox's own display, later | The game's buffs keep their Edit Mode place, so the new minimap does not touch them. HaploBox's own buff and debuff windows (the Unit frames part, `ufBuffs`) get a default place beside the minimap when both parts are on; no second buff display, no move of the game's buff frame (EllesmereUI's minimap never moves the game's buffs; its unit frames draw their own) | Owner's answer; moving the game's Edit Mode buff frame from addon code risks taint; Codex #529: the Unit frames part already owns the buff windows | subject 09 |
| D016 | 2026-12-07 | Buffs part of its own | Owner: the buff and debuff windows move out of Unit frames into a "Your buffs and debuffs" part (Buffs.lua), placed beside the minimap (its right side when the screen has no room on its left); buffs before the info row. Layout keys renamed to buffsPos/debuffsPos and ufBuffs dropped, no migration: the owner ran with Unit frames off, so no saved place is lost in use, and the "uf" prefix belongs to Unit frames (Codex #531 asked; no legacy before the first stable release) | Owner's answer; one owner of the game's buff frames | 09.1, Buffs.lua |
| D017 | 2026-12-07 | Button bag as its own part, lean first | The owner's ask (every addon button behind one button, a left click opens them; MinimapButtonBag and Minimap Button Forever as examples): its own part "Minimap button bag", working with HaploBox's minimap or the game's; per-button pinning and a detachable bag wait until the owner asks for them | Owner's request 2026-12-07; KISS | 02, MapButtons.lua |
| D018 | 2026-12-07 | Minimap default 250, one column, game menu opened directly | Owner (game check): the row and the system buttons should be one line and one column at the default size (270 first, then 250 after the owner found 270 too big: the column left empty room), more lines and columns only on a map made smaller; the game's game-menu button acts only under the mouse (MainMenuMicroButtonMixin:OnClick checks IsMouseOver), so HaploBox's button shows or hides GameMenuFrame itself, out of combat (Esc in combat) | Owner's request; client source | 01, 03, Minimap.lua |
| D019 | 2026-12-07 | Owner's screen pass: bars and row | Owner (game check): the main action bar starts right above the XP bar (or the reputation bar on top of it), the others stacked above as before (DataBars tells its height, "DataBarsPlaced"); every game action bar is hidden while HaploBox's bars run, also those whose HaploBox bar is off (the game's main and vehicle bars stay tied to HaploBox's main bar, which carries the vehicle page); macro names on HaploBox's buttons as on the game's; the info row compact like EllesmereUI's ("107fps", "20ms"; the coins a choice, all three by default, after the owner asked: "default should show all"), items spread across the row, frame rate and latency with room reserved so the row does not jump | Owner's requests; behaviour from Bartender4 for the bars | 03, ActionBars.lua, DataBars.lua, Minimap.lua |
| D007 | 2026-12-07 | Button collection method | LibDBIcon buttons first, then a pcall-guarded scan of minimap children with an ignore list; buttons reparented into the HaploBox flyout and watched by post-hooks; never another addon's methods replaced (MBB's overrides rejected); out of combat only | research §5 | 02 |
| D008 | 2026-12-07 | Chat method | Skin and filters on the game's chat frames, no own display engine; no `FCF_*` hooks, no window selection or closing from Lua; new temporary windows found from UPDATE_CHAT_WINDOWS; history and copy read `GetMessageInfo` under pcall and drop secret values; only WHISPER, BN_WHISPER and CHANNEL lose stickiness | research §4-5 (EllesmereUI's taint rules, Leatrix's direct settings) | 04 |
| D009 | 2026-12-07 | Automation and system method | Event-driven and combat-checked like Leatrix Plus, in HaploBox's own code; error text: UI_ERROR_MESSAGE unregistered from UIErrorsFrame while on, an allowlist shown on HaploBox's own line (HaploBox's own messages stay); flight times measured per route by HaploBox from its existing taxi hook, no shipped data (Forever has no duration API); camera by the `cameraDistanceMaxZoomFactor` CVar | research §4-5 | 05, 06 |
| D010 | 2026-12-07 | Map ownership while Leatrix Maps stays | HaploBox's map parts (coordinates, no fade, move, scale) are each off by default; the options page says which Leatrix Maps option to switch off first when Leatrix Maps is loaded; the move and scale follow Leatrix Maps' design (own mover, `SetPoint` only when the map is not protected or out of combat, after-combat queue) | Owner: "Small part, keep Maps"; Codex #519 | 07 |
| D011 | 2026-12-07 | No third-party tooling | Forever addons for these parts (NytheraMinimap, SenMinimap, FlareUI, ForeverPlus) are ideas at most; nothing installed | All-in-one goal (roadmap) | research §6 |
| D020 | 2026-12-08 | Flight times: shipped leg lengths plus learning | The flight timer estimates a route from the length of its legs (FlightData.lua, built by tools/flight_data.py from the live WoW Forever client's TaxiNodes, TaxiPath and TaxiPathNode tables via wago.tools: 30 yards a second plus 2 s a leg) and counts down the time last measured for that exact route (every stop) by any character on the account; it looks like Leatrix's bar (stop marks, next stop row). Replaces 06.2's "learned per route, not shipped data" and the per-character store | Owner 2026-12-08 (screenshots; chose "own table + learn"); Codex #580/#581 (wowf product, hop checks) | 06 |
| D022 | 2026-12-08 | Layout positions keep their distance to an anchor | A saved corner keeps its distance to its nearest screen anchor (left, centre or right; bottom, middle or top, chosen once from the screen thirds) when the layout moves to another screen size, instead of being scaled by the screen ratio; layout strings and batches are HBL2, HBL1 refused, no carry-over. The team buff and debuff windows use the same corners (their screen-fraction store removed) | Owner 2026-12-08: the action bar "jumps" onto the main bars in the smaller multibox window (frames keep their size, so scaled corners overlap); "do it" for the aura windows; Codex #599, #603 | Profiles.lua, ProfileShare.lua, Auras.lua |
| D023 | 2026-12-08 | Bag bar: HaploBox's own, the game's put away | With the Bag window part running and its Bag bar switch on (the default), the game's BagsBar is parked and HaploBox's bar (backpack, equipped bags, keyring when the game offers it) sits bottom right, hidden until the minimap's bag bar button or /hb bagbar shows it; its own switch gives the game's bar back. Not a reskin of BagsBar (an Edit Mode system the game re-lays and shows on override bars) | Owner 2026-12-08 ("hide it", button on the minimap row, keyring included); Codex #605 (plan), #608 (final review) | Bags.lua, Minimap.lua |
| D024 | 2026-12-09 | Gatherer map check deferred | The owner check of the gatherer map on followers (08.3) moves to a "to check" after all plans (roadmap notes); subject 08 closes with it deferred, and the plan's gate counts it as explicitly deferred | Owner 2026-12-09: "leave a 'to check' when all plans are done for the gathering on followers"; merge approved | 08, manual-actions.md, docs/roadmap.md |
| D025 | 2026-12-09 | Gate's dungeon run carried forward | The no-taint dungeon run (G.1 and its §7 line) was not done; the plan closes with it unverified and carried to the "to check when all plans are done" note with the gatherer map. A close-out decision taken on the owner's words, not an owner waiver of the check | Owner 2026-12-09: "finish this plan ... then merge to main (approved)" and "finish anything you can without me ... leave what you cant till then"; the owner played the completed subject checks and reported no blocked-action message | §7, manual-actions.md G.1, docs/roadmap.md notes |

---

## 5. Master progress tracker

| Done | # | File | Status | Owner summary | Human actions mirrored? |
|---|---|---|---|---|---|
| [x] | 00 | `docs/plans/archive/screeninfo/00-tooling-research-and-readiness.md` | DONE | agent: 8 | n/a |
| [x] | 01 | `docs/plans/archive/screeninfo/01-minimap.md` | DONE | agent: 2; product-owner: 1 | yes |
| [x] | 02 | `docs/plans/archive/screeninfo/02-minimap-buttons.md` | DONE | agent: 2; product-owner: 1 | yes |
| [x] | 03 | `docs/plans/archive/screeninfo/03-info-and-data-bars.md` | DONE | agent: 2; product-owner: 1 | yes |
| [x] | 04 | `docs/plans/archive/screeninfo/04-chat.md` | DONE | agent: 3; product-owner: 1 | yes |
| [x] | 05 | `docs/plans/archive/screeninfo/05-automation.md` | DONE | agent: 2; product-owner: 2 | yes |
| [x] | 06 | `docs/plans/archive/screeninfo/06-interface-and-system.md` | DONE | agent: 2; product-owner: 2 | yes |
| [x] | 07 | `docs/plans/archive/screeninfo/07-world-map.md` | DONE | agent: 1; product-owner: 1 | yes |
| [x] | 08 | `docs/plans/archive/screeninfo/08-gatherer-map.md` | DONE (owner check deferred, D024) | agent: 2; product-owner: 1 | yes |
| [x] | 09 | `docs/plans/archive/screeninfo/09-buffs.md` | DONE | agent: 2; product-owner: 1 | yes |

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
10. **Lessons land in `docs/plans/archive/screeninfo/lessons.md` as they happen**, not at the gate — per-plan run-notes that die with the folder. Durable lessons migrate to the roadmap's Program lessons at §7.
11. **Code and public metadata are plan-agnostic.** Comments, test names, commit messages, branch names, PR titles, and identifiers must read as permanent project artefacts. Never reference the plan, slices, box IDs (`<subject-id>.<box-number>`), decision-log entries (`D###`), or this file — they vanish when the plan is deleted after go-live (see Purpose). A dangling `// see 03.2` or `// per Decision D007` becomes a broken reference in production. Put the *why* directly in the comment. (A durable design rationale belongs in an ADR, not a plan ref — see §4 ADR promotion.)
12. **Captain Hindsight review before subject close.** Before marking a subject `DONE`, run the subject's Hindsight checkpoint. Record Keep / Fix before closing / Record / Risk / Verdict in the subject file. A `DO NOT CLOSE` verdict is a blocker: add or reopen boxes, update §4 decisions, or append lessons before closing.
13. **Tooling research before implementation.** Every plan starts with subject `00 - Tooling Research And Readiness` unless explicitly waived in §4. No implementation subject starts until subject 00 records repo context, baseline verification, stack best practices, official sources, and any approved Skills/MCP/tooling setup. A waiver must explain why the research step is unnecessary or unsafe for this plan.
14. **All plans are resume-safe.** A checked box must be backed by a durable checkpoint: plan updates, verification note or blocker, commit, and push (no-remote exception per the Checkpoint gate). One checkpoint may cover several related boxes, but no box is ticked merely because work exists in an unpushed workspace.
15. **Parallelism is opt-in.** Start in `solo` unless multiple workers are known upfront. If the plan changes to `parallel`, add a §4 decision and fill the Parallel work tracker before concurrent subject work starts.
16. **Documentation ships with the change.** Every box runs a *documentation-impact review*: name which docs the change touches and update them in the *same* checkpoint, or record `n/a` with a one-line reason (in the Progress log, confirmed at the §7 gate). The trigger is broad — behaviour, architecture, commands, usage, configuration, setup, troubleshooting, or developer workflow. The scope is every doc a user *or* contributor relies on, not only user-facing ones: README, usage/setup guides and HOWTOs, CHANGELOG/release notes, API/command/config reference, architecture and design docs, developer-onboarding/contributor docs, troubleshooting/runbooks, examples, wiki pages, and prompt/skill docs. (Durable architecture *decisions* still graduate to an ADR per §4; this rule covers the prose docs around them.) Docs are a durable knowledge sink that survives the disposable plan folder (alongside ADRs and the Program lessons in docs/roadmap.md); plan files are not the place for knowledge a future user or contributor needs. Update docs to match what *shipped*, never what was planned.
17. **Reuse and integrate before adding.** No implementation box starts until that subject's `## Integration analysis` records where the change belongs, what already exists, what is reused or extended, the chosen integration point and why, and whether it supports or conflicts with the project vision/ADRs. Prefer expanding, connecting, or refactoring existing code over new parallel code; new code is justified only when no existing surface fits. (Lesson: agents accrete duplicate code when they skip the prior-art check — see the 00.2 prior-art map and 00.1 vision review.) **Wire or delete:** new public surface (a function, endpoint, flag, command, or export) ships wired to a real non-test caller, or is explicitly disclosed as library-only/unwired — in the docs or a §4 decision — never as undisclosed dead surface a later cleanup-audit has to discover.
18. **Fully modular.** Every module, and every feature inside one, can be switched off by the user. A switched-off module never runs its enable step, so it registers no events, hooks, frames, timers, comm kinds or slash words. No module hard-requires another; shared needs (events, comms, saved settings, options, slash) live once in core.
19. **No behaviour change to what the owner plays with.** The game is meant to load D:/repos/HaploBox (main) through a junction; on 2026-12-04 the junction (World of Warcraft/_forever_/Interface/AddOns/HaploBox) pointed at D:/repos/HaploBox-dev, so a /reload ran the working tree. Before an in-game check the owner confirms which tree the junction points at. All HaploBox work happens on branch `all-in-one` in the worktree D:/repos/HaploBox-dev; main and the junction are never touched by the agent. No compatibility code until the first stable release (D003): saved data, settings keys and team messages may change freely, since every toon runs the latest build. Behaviour the owner uses stays unless a subject says otherwise.
20. **Learn from the best, licence-clean.** For every feature several installed or reference addons implement, the subject's Integration analysis compares them (index: D:/repos/HaploBox-refs/index) and names the approach taken and why. EllesmereUI (all rights reserved) and Leatrix Plus and Leatrix Maps (licence unknown, presumed all rights reserved) are studied for ideas only, never copied; MBB is Unlicense/MIT (reuse allowed, but HaploBox prefers reparenting to its method overrides). Syndicator and LegacyTracker source is never opened.
21. **WoW Forever only (P020).** Interface 16001, 12.1 engine with vanilla content. No combat log for addons; secret values in combat (P015); call game APIs through the C_ namespaces Forever has. Verify every API on the forever UI source (D:/repos/HaploBox-refs/clones/wow-ui-source-forever) or an in-game check box.
22. **Pair-programmed.** Work runs in a pair session with Codex (review snapshot on); a box closes only after the navigator's AGREE on the real diff.
23. Pre-Mortem obligations live in docs/plans/archive/screeninfo/pre-mortem.md (created when a subject runs its pre-mortem: 01, 02, 04, 06 and 08); every PM-* risk must have Plan refs and a non-Pending resolution before sign-off.
24. **Program file.** docs/roadmap.md is the persistent plan of plans. This plan's close-out updates it: plan table row (status, closing commit, plan-level hindsight summary), lasting decisions and lessons, and refactor-backlog items for earlier work.
25. **Forever API standard.** Rules S-1..S-8 in docs/design-notes.md bind every addon change (secrets, anchors, addon-message blackout in encounters, no secrets in saved data, no combat log, tooltip secure delegates, check the forever UI source).
26. **Secure and fair.** Secure attributes, bindings and frame changes only out of combat, queued otherwise. One hardware click or key press is one action; nothing casts on its own (docs/compliance.md).
27. **Replace, then hide, then retire.** The game's minimap decorations, chat chrome and other frames are put away only while the HaploBox part that replaces them is on (P021); switching the part off gives the game's back. Leatrix Plus stays installed until the owner has checked the HaploBox versions in game and switches it off (manual action); while both run, HaploBox's copy of a feature is the one to keep on.
28. **Behaviour from the best.** Minimap and chat behave like EllesmereUI's (the owner's current setup), automation like Leatrix Plus, each as a HaploBox part in the HaploBox look; differences need a §4 row.

---

## 7. Gate review (run last; tick everything)

> Run only when §5 is fully ticked. §7 is the engineering gate the agent
> ticks; §8 is human acceptance that follows it.
>
> A row that records a number is derived after the last change to its inputs.
> A row that asserts a process was followed is checked against the artefacts
> that would show it.

- [x] All §5 subjects done (or explicitly `ABANDONED` with a §4 row)
- [x] Subject 00 completed, or explicitly waived/abandoned with a §4 row
- [x] Build command from the §2 Verification-commands table passes with 0 errors and 0 new warnings
- [x] Test command from the §2 Verification-commands table passes; coverage gate met if the repo enforces one
- [x] Behaviour verification done for every box that changed runtime behaviour — the changed flow was exercised end-to-end with observed-vs-expected output recorded, not closed on a green build/test exit code alone (see the Checkpoint gate)
- [x] Remaining §2 Verification-commands rows (lint/format, plan-specific gates) pass or are recorded `n/a`
- [x] §1 Risks-and-rollback table reviewed; rollback steps still accurate for what actually shipped
- [x] Cross-cutting principles from §6 reviewed; any plan-specific architecture tests/rules hold
- [x] Every implementation subject recorded an `## Integration analysis`; no unjustified duplication or new parallel code where an existing surface fit (see §6.17)
- [x] New public surface added by this plan is wired to a non-test caller, or is explicitly disclosed as library-only/unwired (in the docs or a §4 decision) — no undisclosed dead surface shipped (see §6.17 "Wire or delete")
- [x] Every non-abandoned subject has a recorded Captain Hindsight checkpoint with verdict `CLOSE`
- [x] Every ticked box has a Progress-log entry and is covered by a pushed checkpoint commit
- [x] Durable architecture decisions promoted to the project's decision log / ADR file (see §4 ADR promotion)
- [x] Documentation-impact review done for every shipped box — user- and developer-facing docs updated to match shipped behaviour (see §6.16 for scope), or recorded `n/a` with a one-line reason
- [x] Current plan/integration branch is pushed (or the no-remote note from the Checkpoint gate applies); `git status --short` has no uncommitted plan/code changes except explicitly deferred or ignored artefacts
- [x] If Collaboration mode is `parallel`, the Parallel work tracker has no stale active owners, unmerged subject branches, or unresolved handoff notes
- [x] Shipped code/tests/comments/identifiers are plan-agnostic — grep the repo **excluding `docs/plans/`** for box IDs (`\b\d\d\.\d+\b`), decision IDs (`\bD\d{3}\b`), the literal `docs/plans/archive/screeninfo/`, the plan filename `ScreenInfo-Plan.md`, and `\bslices?\b`; zero hits after triaging false positives (version strings can match the box-ID pattern; "slice" may be a legit domain term). See §6.11
- [x] Commit messages are plan-agnostic — `git log <base>..HEAD` mentions no box IDs, decision IDs, `docs/plans/archive/screeninfo/`, `ScreenInfo-Plan.md`, or `slice`/`slices` (apply the same false-positive triage; file grep does not cover commit messages)
- [x] Branch names and public PR titles/descriptions are plan-agnostic if used
- [x] `docs/plans/archive/screeninfo/manual-actions.md` — every human-owned box resolved or explicitly deferred
- [x] Run the `cleanup-audit` teardown review (whole-repo sweep) before sign-off, **or** waive it with a §4 Decision-log row. Triage every finding: fix-now / fold into a *new* plan / won't-fix with a reason. Report-only.
- [x] `docs/plans/archive/screeninfo/lessons.md` reconciled; lasting lessons migrated to the Program lessons in docs/roadmap.md, each ending with its origin commit.
- [x] If docs/plans/archive/screeninfo/pre-mortem.md exists, every PM-* risk has a terminal Resolution; Captain Hindsight calibration is recorded for every risk whose outcome is observable; unelapsed observation horizons are Inconclusive rather than false positives; every CH-MISS-* row has a future lesson.
- [x] R006 explicitly deferred by the owner before subject 01 started (D002).
- [x] Every new part can be switched off, and tests/test_cold_load.lua covers it (a part that is off makes no frame, hook, script, event or registry call); with the part off, the game's own minimap, chat and map are back after /reload.
- [ ] No taint: with every new part on, the owner plays a dungeon, whispers and opens the map in and out of combat with no "blocked action" message (manual-actions.md). NOT DONE: carried to after all plans (D025).
- [x] Owner played the branch in game (junction pointed at the worktree) and confirmed no regression; mirrored in manual-actions.md.
- [x] Branch `all-in-one` merged to main only by the owner's decision: approved 2026-12-09, fast-forwarded to 3606bee (origin/main and origin/all-in-one both at 3606bee, checked after the push).
- [x] docs/roadmap.md updated: plan row DONE with closing commit and plan-level Captain Hindsight summary; lasting decisions and lessons moved there; refactor-backlog items recorded for anything earlier work should change; change-log row.
- [x] The owner switched off Leatrix Plus after checking its replacement, mirrored in manual-actions.md.
- [x] No compatibility path left: grep the addon for migrations, old-format readers and "older build" tolerance; zero hits after triage.
- [x] Plan handed to reviewer for §8 sign-off

---

Gate notes (2026-12-09): python tests/run.py 1344/1344 behaviour tests, lint 0 warnings, after the audit fixes. Plan-agnostic greps over the repo outside docs/plans: no decision IDs, plan paths or "slice"; commit subjects since the last merge carry none (one commit of the imported WoWWindowKit history (2026-11-14) names that project's own "PM-2": left, pushed history is not rewritten). Compatibility grep: the layout-undo version story and Nodes' GetMouseFocus fallback removed; the remaining "legacy" hits are WoW Forever's Legacy talent tree and micro button. Cleanup audit docs/reviews/cleanup-audit-2026-12-09.md triaged (quick fixes shipped, R017-R022 in the backlog). Human-owned boxes: 08.3 deferred by the owner (D024); G.1's dungeon run not done, carried forward by a close-out decision (D025); every other one done. tests/test_cold_load.lua walks every part (HB.modules), the new ones included.

## 8. Acceptance / sign-off

| Date | Reviewer | Result | Notes |
|---|---|---|---|
| 2026-12-09 | owner | Approved: finish and merge to main | The gatherer map check (08.3, D024) deferred by the owner; the dungeon run for taint (G.1) not done and carried to after all plans (D025, roadmap notes) |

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
- If docs/plans/archive/screeninfo/pre-mortem.md exists, calibrate the PM-* risks relevant to this review target and append any unpredicted material failure as the next CH-MISS-*; do not rewrite the original prediction fields.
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