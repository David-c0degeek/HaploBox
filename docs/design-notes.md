# Design notes: open exploration issues

These notes cover issues #2, #4, #5 and #8. The owner approved the designs on
2026-11-17, and #2, #4 and #8 may be built and tested offline. Checks in the real
client still gate any recommendation to use a feature and the closing of its
issue. The policy rules in [compliance.md](compliance.md) apply to all of
them: no input broadcasting, no gameplay started by a message from another toon,
and no way around a client restriction.

Statements marked **verify** are assumptions from source code or other people's
reports. Nobody has tested them in the game.

## #2: Team frame rows driven by SecureGroupHeaderTemplate

### Fix (2026-11-17): names in the header's list

The header matches its name list exactly, case and realm included, against
`UnitName` plus `-realm` when the game gives a realm. A team list typed as
`haplina` lost that member's row in the game while HaploBox still counted the
member as present, so no AWAY row showed either. Each member in the party is now
listed by the game's own spelling (`HB.HeaderName`, also used by `Cast.lua`).

- **Limit:** a member who is away when the list is set is still listed by the
  stored spelling. If that spelling differs from the game's and the member joins
  in combat, its row comes only when combat ends.

### Problem

Rows are `SecureUnitButtonTemplate` buttons bound to unit tokens (`party1` and so
on). Addons cannot rebind them in combat. When the group changes in combat the
tokens move, and a row can click-target a different character than its label
shows. HaploBox dims such a row and shows `?` until combat ends, but the click
still goes to the wrong unit.

### Design

- **Secure rows:** let a `SecureGroupHeaderTemplate` header create and bind the
  rows. The game rebinds header children in combat. The intended invariant is
  that a row's unit and its label never disagree. To get that, the label is drawn
  from the row's own `unit` attribute in `OnAttributeChanged`, never from
  HaploBox's team list.
  - **verify:** that the invariant holds in combat on every target client.
  - Evidence so far:
    [SecureGroupHeaders.lua](https://github.com/Gethe/wow-ui-source/blob/live/Interface/AddOns/Blizzard_RestrictedAddOnEnvironment/SecureGroupHeaders.lua)
    in the generated retail UI source has `NAMELIST` sorting and in-combat
    rebinding. This covers current retail source only, not Forever or Classic Era
    and not live behaviour.
- **Order:** set `sortMethod = "NAMELIST"` and `nameList` to the team order
  (leader, tank, healer, then DPS). Set both out of combat whenever the team
  changes. Group members outside the team are left out by the name list.
  - **verify:** what the header does with a name that matches nobody, and with
    names that carry a realm.
- **Show the player:** `showPlayer = true`, `showParty = true`, and
  `showRaid = false` while the team setup is party-only.
- **AWAY rows:** team members who are not in the group get ordinary, non-secure
  placeholder rows under the header. These cannot be clicked to target, which is
  correct because there is no unit to target.
- **Sizes and Mini Heal:** the header lays children out with `point`,
  `xOffset` and `yOffset`. Row size changes happen out of combat through
  `initialConfigFunction` or by resizing the existing children. The existing
  combat deferral (`pendingLayout`) stays for size and view changes.
- **Hooks:** the row hooks (`create`, `size`, `refresh`, `clear`) keep their
  contract. `create` runs from the header's `initialConfigFunction` and its Lua
  callback, out of combat.

### Risks and checks

- **verify:** that `SecureGroupHeaderTemplate` exists and behaves the same on
  Forever 16001.
- `initialConfigFunction` runs in a restricted environment. Anything that is not
  secure setup must happen in an insecure callback after the child exists.
- The header can create children in combat. Those children must work with no Lua
  setup until combat ends: give the template its look in XML, not in Lua.
- Test in game: someone joins and leaves in combat, a reload in combat, a group
  converted to raid, and someone going offline.

### Outcome

When this works, `markStaleRows` and the `?` state are no longer needed for the
secure rows. Until then the current mitigation stays, and #2 stays open.

## #4: Trusted leader handover and role-based follow and assist controls

### Policy line

Switching game windows belongs to the window tool (HaploBox Desk, formerly WoWWindowKit), not to the
addon. HaploBox does not forward or inject keys. In the game, a handover is one
explicit key press or click on the toon that becomes the leader.

### Handover protocol

- **Who:** only a member of the accepted team can take over. Use the existing
  binding "Make this toon the leader" (`HB.MakeMeLeader`), or a new `/hb lead`
  that does not rebuild the team.
- **Roster:** a new message (a free kind, not one used by the fork) carries
  `leader|rosterHash|epoch`.
  - Receivers accept it only when the sender is in their current roster and the
    hash matches their roster.
  - Roles and team order do not change. Only the leader name changes.
  - A different roster still goes through the existing acceptance popup.
- **Order of offers:** the epoch grows across reloads, as share ids do. A lower
  epoch is stale. When two offers have the same epoch, the lower normalized name
  wins, so every toon picks the same leader.
- **Not automatic:** a dead or disconnected leader is not replaced. The player
  hands over by hand. The HaploBox leader is separate from the Blizzard party
  leader, and the UI shows both.
- **Combat:** the leader name is addon state and can change in combat.
  Protected controls (follow and assist buttons, macros) update only when combat
  ends. Until then they show "pending" on the team frame.

### Role controls

- Add secure buttons such as `HaploBoxFollowLeader`, `HaploBoxAssistLeader` and
  `HaploBoxFollowHealer`.
  - Their attributes (for example `type = "macro"` with `/follow <name>`, or
    `type = "assist"` with `unit`) are set out of combat from one resolver.
  - User macros use `/click HaploBoxAssistLeader` and never contain character
    names.
- The healer resolver is shared by the follow indicators, the macros and the
  team frame. It counts the Blizzard HEALER role among the accepted team members
  in the group, the player included, and needs exactly one.
  - None or two or more: "Follow healer" does nothing, and the settings say why.
    This follows the JCDR fork, which leaves its follow macro inert in the same
    cases rather than guessing.
  - Stored HaploBox roles are not read by the resolver. They matter only because
    HaploBox applies them as Blizzard roles (`HB.ApplyRoles`), so both always
    come from the same source.
- Never follow yourself. The healer's "Follow healer" follows the leader. On the
  leader it follows the healer (owner decision, after the game check); a leader
  that is the healer, or no or several healers, makes it do nothing. A leader
  and a healer who both press it follow each other: two manual presses.
- Key bindings live under Keybindings > AddOns > HaploBox, with no keys
  assigned. Existing bindings and the focus target are left alone.
- **Safe states (from the JCDR fork):** role controls are inert solo, in raids,
  and before the group is confirmed; someone outside the team in the party
  changes nothing (owner decision). They become inert again at
  login until the group is confirmed. Attribute changes happen only out of
  combat; a change asked for in combat waits and is shown as pending.
- **Not from the fork:** it targets `party1` as the leader. `party1` is only the
  first other member in that client's list. It is often the leader when the
  leader formed the group, but not after members leave or the leader changes.
  These controls use the resolved leader name instead.

### Open questions

- **WoWWindowKit finding (read 2026-11-17, `c381c9e`):** `KeyboardHook.cs`
  `HandleKey` swallows a swap key's key-down and its key-up when a managed WoW
  window is in front (`return 1` from the low-level hook), so the game never
  sees F2/F3. Letting the key through would deliver it to the window being left,
  not the new one, and sending it to the new window would be key injection.
  So the flow stays two presses: switch with WoWWindowKit, then press the
  HaploBox take-over binding. Any WoWWindowKit change is a separate piece of
  work in that repository.
- **Built (offline, 2026-11-17):** `Lead.lua` has the handover and the three
  role controls as described above.
- **Crown (owner request):** after an accepted handover, the toon holding the
  party lead calls `C_PartyInfo.PromoteToLeader(<party token>, true)` (the
  unit popup's own call); two seconds later, if the crown has not moved and no
  newer handover came, it asks the player to promote by hand. A new party
  leader runs the loot check (`PARTY_LEADER_CHANGED`). Checked in the game: it
  works without a click out of combat and is refused in combat, so a handover
  accepted in combat promotes once when combat ends (the newest handover only).
- **Lead button (owner request):** a plain (not secure) button on every team
  member that is not the leader, in a party (an outsider in it changes nothing); a click runs
  `HB.TakeLead()`, also in combat. The followers' secure buttons update when
  combat ends, as for any leader change.
- **Succession (planned, not built; owner request: off by default, owner picks
  the order).** Follower buttons would pick, at click time, the first living toon
  of a succession order. Pre-mortem risks from the review, kept as written:
  - Risk 1 (high): secure disarm can be undone by candidate BUILD logic [evidence:
    Cast.lua DISARM/BUILD and test_cast combat-disarm tests]. Existing tests prove
    blank prefix remains blank; a new candidate-selection pre-click can
    accidentally repopulate it. Guardrail: separate OOC-granted
    eligibility/generation from candidate selection; DISARM revokes it and
    candidate tokens, every subsequent click stays inert until OOC refresh. Test
    multiple post-disarm clicks and roster-token reassignment, plus succession
    off preserves current behavior.
  - Risk 2 (high): order-authority divergence [evidence: Lead.lua handover
    validates rosterHash; proposal O omits it and allows editing any toon while
    only leader publishes]. Follower edits can remain local forever; delayed
    old-roster O can apply if names overlap. Guardrail: define one published
    source of truth (leader-only editor, or follower drafts explicitly sent for
    leader acceptance), validate a complete deduplicated current-roster
    permutation atomically with roster hash and bounded message length, and
    specify monotonic revision behavior across handovers/reloads. Tests:
    follower edit cannot silently become local active order, stale O after
    roster change rejected, older/duplicate O ignored, new leader can publish
    newer order.
  - Unknowns before enabling: name conditionals with `exists`/`nodead` at run
    time, and building the follow macro text in restricted code.
- **Assist from a macro (owner request, after the game check of #8):**
  `HaploBoxAssistLeader` is `type = "assist"` with `unit = <leader name>`
  (`SECURE_ACTIONS.assist` calls `AssistUnit`), so `/click HaploBoxAssistLeader`
  works inside the player's own macro; the follow buttons stay `type = "macro"`
  (no secure follow action; a key binding is not a nested macro). All three act
  once, on the up edge (`useOnKeyDown = false`). Unlike HaploBoxAssist this
  changes the player's target, and when it does nothing (solo, outsider, leader
  without target) the macro's next line uses the player's current target.
- Raids and teams of more than 5 wait for #2.

## #5: Gathering nodes found by followers, shown on the leader's minimap

### What the client allows

The [PartyGatherRadar](https://www.curseforge.com/wow/addons/partygatherradar)
author reports that Forever build 70862 gives a minimap icon's name only while the
real cursor is over it. This is the author's report, not Blizzard guidance.
- **verify** this on the installed build.
- HaploBox does not move the cursor, does not scan the minimap and does not read
  pixels or memory.

### Design under that limit

- **Sources:** two observations, both made by a player on the follower:
  - **hover:** the player moves the mouse over a minimap node, and the minimap
    tooltip names it. Position is taken from the cursor's offset from the minimap
    centre, the minimap zoom and rotation, and the player's map position.
    - **verify:** whether the zoom can be read, and how accurate the result is.
  - **gather:** the follower gathers a node, and the loot or spell event gives
    the node type and the player's position.
- **Report:** `type|mapID|x|y|source|time` by addon message, only to the
  current leader, only from accepted team members. Messages are rate limited.
- **Leader map:** the leader merges reports that are close together, stores at
  most a fixed number, and lets markers expire (for example after 10 minutes).
  - A marker says "seen by <toon> <n> min ago". It never says the node is there
    now.
  - A gather report removes the marker. A missing report proves nothing.
- **Instances:** no reports where the player position is hidden.
- **Settings:** share on/off on each follower (off stops sending at once), and
  show on/off, herbs and ore, and expiry on the leader.

### Built (offline, 2026-11-17): `Nodes.lua`

Turned off for now (owner, 2026-11-17): the "nodes" module is off by default (`default = false` in Nodes.lua). Off, it registers nothing, has no Gathering settings and no `/hb nodes`; Settings > Modules switches it on after `/reload`. Saved node settings are kept. `tests/test_nodes.lua` switches it on to keep the code tested.

- **hover:** a read-only hook on `GameTooltip` (OnShow, SetText, and OnUpdate every
  0.2 s, since WoW Forever changes the shown text natively). Owner `Minimap`, or
  `UIParent` with the frame under the mouse (`GetMouseFoci`/`GetMouseFocus`) being
  the minimap or a pin on it; without that API the minimap circle decides. Only
  known node names count: an English Classic Era list, plus names the player
  gathered (`nodeNames`, at most 200). Secret text is never read: in the game WoW
  Forever's minimap tooltip text is secret, so minimap hovers do not work there.
- **unknown (owner decision, opt-in `nodeUnknown`, off by default):** a secret
  tooltip with the mouse on the minimap (owner `Minimap`, or the focus API says
  minimap; without a focus API nothing) is reported as kind `u`, name `?`,
  source `h`, at the cursor spot after the same visible/circle checks. Only
  `issecretvalue` touches the text; the per-tick cache keys a secret tooltip by
  owner and cursor. The leader accepts `u` only with `?` and `h`; a named
  sighting nearby replaces it, a `?` near a named marker is dropped, a gather
  removes it and blocks older `?` reports there. `nodeUnknownShow` hides them.
  Older leaders refuse kind `u` (bad format) until updated.
  Limits after the owner saw it fill the minimap (any icon with a secret name
  counts; it cannot be narrowed to nodes): one `?` per follower per 15 s (latched
  only once queued), `u` merge radius 4x the node radius, 2 minute life, at most
  3 kept (newest), and the leader's own position within 25 yards removes a `?`
  (in the same refresh and map read as the pins, also while hidden). Named
  markers keep their radius and expiry.
- **world:** the same tooltip with the world under the mouse (nil focus or
  `WorldFrame`) reports the player's own position with source `w`, each name at
  most every 30 s. The leader's pin says "near here: where <toon> stood"; an exact
  sighting merged into it makes it exact.
- **gather:** `UNIT_SPELLCAST_SENT` stores the cast GUID and target name for Herb
  Gathering or Mining. Only `UNIT_SPELLCAST_SUCCEEDED` with the same GUID reports
  and learns. A failed or interrupted cast with that GUID, or a new cast, clears it.
- **Report:** `N|h or o|mapID|x|y|h or g|server time|name`, x and y in 1/10000, as
  an addon whisper (whisper only) to the current leader. Queued at one per second,
  at most 10. The same observation is sent once a minute. The leader, team and
  sharing are checked again when each message goes out.
- **Leader:**
  - Accepts reports only from team members in its group, younger than the expiry
    and at most 60 s in the future. It merges the same name within 0.003 map units
    and keeps the newest time.
  - A gather removes the marker and leaves a tombstone, so an older hover that
    arrives late cannot bring the marker back.
  - At most 100 markers. Pins on the minimap are placed with the same zoom and
    rotation maths and hidden outside the visible map: its circle, or the whole
    square when the minimap is square (`GetMinimapShape`, HaploBox's Minimap part).
- **verify:**
  - the minimap tooltip text for nodes (one line, names split by newlines);
  - the zoom table (yards per zoom level, indoor and outdoor);
  - `GetPlayerFacing` with a rotating minimap;
  - `C_Map.GetWorldPosFromMapPos` for map size;
  - the accuracy of the position;
  - the event arguments for the cast GUID on Forever.

### Fallback

If hover data is not available, the only option is a marker the player places by
hand. HaploBox will not ship a spawn database shown as live nodes.

## #8: Spell macros that assist the leader in a team and cast normally solo

### Built (offline, 2026-11-17): `Cast.lua`

This replaces the `/assist` candidate below, which stays for the record.

- **Buttons:** `HaploBoxAssist` (damage) and `HaploBoxHelp` (heals, HoTs, buffs).
  The player's own macro is `/click HaploBoxAssist Frostbolt`: `/click` passes the
  second word as the mouse button, and a `SecureHandlerWrapScript` pre-click
  snippet (it runs before the button's own click) evaluates the conditions below
  with `SecureCmdOptionParse` and sets `type` "spell", `spell` and `unit` (`_`
  becomes a space; no match: no type, nothing cast). Not `type` "macro": checked in
  the game, a macro started from the player's own macro is ignored (typing the
  `/click` worked, the same line in a macro did not). Without a rank the game
  casts the highest rank. A leading `!` (`!Shoot`) reaches `CastSpellByName`
  unchanged but, checked in the game, a second press still stops the wand: the
  `!` only holds in a `/cast` line. For that, the player's own macro uses
  `/click HaploBoxAssistLeader` then `/cast !Shoot` (see #4). Control characters, `; [ ] / | \` and the real mouse
  button names give an empty text. Not yet checked: that WoW Forever's `/click`
  passes any word through as the button.
- **Damage:** `/cast [@<leader token>target,harm,nodead] <spell>`. Without a living
  enemy target on the leader nothing is cast, and the player's target never
  changes, so a failed assist cannot hit an old, unrelated enemy.
- **Help:** `[mod:shift,@player][@<leader name>,help,nodead][]` (the last `[]` becomes
  `[@target,help,nodead][@player]` while the game's `autoSelfCast` is on: a button
  cast with no unit gets no auto self-cast, found in the game); no mouseover
  (owner decision). The leader is named, so a moving party token cannot redirect it.
- **Secure disarm in combat:** a party token can move in combat, so armed damage
  buttons are emptied by secure code on any group change:
  - a leader-only `SecureGroupHeaderTemplate` runs `refreshUnitChange` on every
    roster or name update (source: `SecureGroupHeaders.lua` `configureChildren`,
    live retail);
  - `_onattributechanged` runs when the leader's row loses its unit;
  - a state driver runs on any change away from a party.
  HaploBox arms the buttons again only out of combat, after checking the group.
- **Off switch:** opt-in, saved (`castAssist`). Normal casts in solo, raid or
  unconfirmed groups and on the leader. Someone outside the team in the party
  changes nothing (owner decision, 2026-11-17: only the loot changes); the toon
  itself must be in the team.
- **Mixed parties, pre-mortem (2026-11-17), kept as resolved:**
  - Risk 3 (high): with "team" no longer required, nothing proves that this toon
    and the stored leader belong to the accepted team. Resolution: assisted
    casting and the role keys require `HB.IsTeamName(player)` and
    `HB.InTeamOrder(leader)`; the healer role counts team names only. Tests: a
    toon outside the team gets plain casts and no keys; a stored leader outside
    the team order arms nothing.
  - Risk 4 (medium): fan-out to each team member loses the old queue and
    cancellation rules. Resolution: per-recipient stats keys (`Sm>` for the
    mixed route, `S>` for the leader-only route, never merged); heal routes
    tracked per recipient; every stop is checked again when it goes out (a
    party stop that finds someone else in the party goes to each team member by
    whisper instead). Tests: queued copies dropped when a member leaves the
    team, when the group turns team-only, and a queued party stop after an
    outsider joins.
- **verify:** that the header, `refreshUnitChange`, `_onattributechanged` and the
  state driver behave like this on Forever. Also verify
  `@<token>target` and `@<name>` in macro conditionals, and that `/click` reaches
  a hidden secure button there.
- **Gap:** a leader change by handover in combat (#4) is not a group change, so it
  does not disarm. Armed damage then follows the old leader's target, which is
  another team member's, until combat ends.

### Mechanism

- A secure button, `HaploBoxAssist`, is the only thing HaploBox changes. It is
  set out of combat:
  - **in an accepted team, on a follower:** `type = "assist"` with the leader's
    unit token.
  - **otherwise** (solo, a random group, on the leader, or the leader not in the
    group): the button does nothing.
- **Candidate macro (unverified; not a recipe):**

      #showtooltip Frostbolt
      /click HaploBoxAssist
      /cast Frostbolt

  HaploBox would not edit this macro or need character names. Solo, the click
  would do nothing and Frostbolt would cast at the current target as normal.
  Do not recommend it until the targeting checks below pass.
- **Groups:** the button is active only when this toon and the leader are in the
  accepted team (`HB.GroupStatus()` is "team" or "mixed"; owner decision
  2026-11-17: an outsider changes only the loot). In a random group it stays off.
  Being in some group is never enough.
- **Combat:** the button is updated only out of combat. If the leader or the
  group changes in combat, it keeps its old setting until combat ends. The team
  frame shows "assist: pending".
  - The leader unit token can move in combat (#2). Until #2 is solved, the button
    is set to the leader's unit token and also checked by name when combat ends.
  - A pending notice does not make a stale binding safe. It only tells the player.

### Fail-closed targeting: required before any recommendation

When assisting fails, the cast must not go to an old, unrelated enemy. Nothing in
this design does that yet. A dead-target clear would not help, because the old
enemy can be alive.
- **verify:** what `/assist` does when the leader has no target, or the target is
  friendly, dead or out of range. Does it keep the follower's current target or
  clear it?
- **verify:** the same during a combat roster change and a team-to-solo change
  in combat.
- If the old target can survive a failed assist, this mechanism is not safe as
  designed. A different secure design is needed, or a manual alternative.
- **Off switch:** an on/off setting on each toon (default off). The team frame
  shows the current state.
- **Heal variant (from the JCDR fork):** for heals, a candidate conditional is
  `[mod:shift,@player][@mouseover,help,nodead][@<leader>,help,nodead]`: Shift
  heals yourself, then a living friendly unit under the mouse, then the
  fallback. Heals fail closed by nature (`help` refuses an enemy), so this
  variant carries less risk than assist. **verify** on Forever, and keep the
  fallback a resolved name or the button's unit, never `party1`.
- **Fork assist pattern rejected:** its DPS macros use `/assist party1` followed
  by `/cast`. That has the fail-open problem above, and `party1` is not always
  the leader.
- Focus is not used.

### Not doing

- No `EditMacro` rewrites of user macros. If HaploBox ever creates macros of its
  own (as the fork does), it rewrites one only while its text still matches
  exactly what HaploBox wrote, and never a macro the player has edited.
- No actions started by leader messages. A leader message changes only the
  leader name, which the button reads out of combat.
- No Frostbolt example in the README until it has been tried on Forever.

## Spell macro picker

- **Risk: macro ownership.** The fork review found that rewriting managed macros could erase later edits. The picker creates character macros on demand and remembers their names per toon. Repeated drags resolve the current macro index by name. Existing macros are picked up as-is. Tests cover name collisions, body edits, and a retry after pickup fails.
- **Risk: stale tank slots.** Heal tank first cast at the tank's party token, guarded by a secure roster header like Assist. That header disarmed on every refresh, so a level-up in combat (a roster or name update) silenced the macro until combat ended. Heal tank now aims at the tank by name, as Heal leader aims at the leader, so a moved slot cannot retarget it and it needs no header. The name is picked out of combat; in combat it stays, even if a second team tank joins, until the next update after combat. A missing, ambiguous or dead tank falls back to the Heal leader fallback (Shift for yourself, then Auto Self Cast). When this toon is the tank it uses @player. A name with a space is covered offline; the live parse on WoW Forever is still to be tried.

## Style kit: how HaploBox frames get their look

`Style.lua` is core and loads early, after `Core.lua`, `Team.lua` and `Profiles.lua`. Frames ask it for their look instead of hard-coding one:

- **Fonts.** Make font strings with HaploBox's own font objects: `CreateFontString(nil, "ARTWORK", "HaploBoxGameFontHighlight")`. The objects are HaploBoxGameFontHighlight, HaploBoxGameFontHighlightSmall, HaploBoxGameFontNormal, HaploBoxGameFontNormalSmall, HaploBoxGameFontNormalLarge and HaploBoxGameFontDisableSmall. Each copies the game's object of the same name and swaps only the typeface, so sizes and colours stay the game's. A string that needs its own size uses `HB.Style.SetFont(fs, size, flags)`. Never call SetFont on a game font object: other UI shares them.
- **Colours.** `HB.Style.Color(token)` returns r, g, b, a. The tokens are accent, bg, border, text, textDim, none and the team frame's status colours. `HB.THEME` is the same table. The accent is teal or the character's class colour, and falls back to teal when the class is unknown or secret.
- **Borders and pixels.** `HB.Style.Border(frame, bg, border)` draws a flat background and four one-pixel edges once and recolours them on later calls. `HB.Style.Pixel(frame)` is one screen pixel in the frame's units.
- **Changes.** A font or accent change re-applies the font objects and the tracked strings at once, then fires the core callback `StyleChanged`. A module that colours something itself registers it in OnEnable (`self:RegisterCallback("StyleChanged", fn)`), as the team frame does.
- **Tooltips.** The "tooltips" module restyles GameTooltip, ItemRefTooltip and ShoppingTooltip1/2 after the game's own SharedTooltip_SetBackdropStyle, on OnShow and in TooltipDataProcessor post-calls. It recolours the NineSlice, draws the one-pixel edge, and sets the kit font on each tooltip's own line strings. It leaves the shared tooltip Font objects and the secure unit health bar alone. Class-coloured names skip units the game keeps secret.
- **Media.** Fira Sans Medium and Bold 4.2, Liberation Sans Regular and Bold 2.1.5 and Atkinson Hyperlegible Regular and Bold 1.006 (all SIL OFL 1.1) are in `Media/Fonts` with their licences. No LibSharedMedia.

## Dispels: aura containers and fixed cure buttons

Built (offline, 2026-12-02): `Dispels.lua`.

- In combat the client hides aura data from addon code (secret values), so Lua cannot know which effect types a unit has. The only way to show them is the game's own aura container (`CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")`): one HARMFUL slot per effect type with `candidateFilters.includeDispelTypes`, styled once in `initializeFrame` with `AddDispelTypeTexture` in the game's own colours. The filtering runs in Blizzard's secure code (Blizzard_AuraContainerUtil.lua); addon code only says which types and which unit.
- `SetUnit` and `SetAuraSlotCandidateFilters` are called only out of combat. When a unit changes in combat (the header rebinds, or another character sits behind the same party token), the cue's plain holder frame is faded to alpha 0 and rebound after combat. Identity is checked by name on GROUP_ROSTER_UPDATE and UNIT_NAME_UPDATE, because an unchanged token fires no attribute change.
- The decurse bar is a SecureGroupHeaderTemplate (SecureActionButtonTemplate children, NAMELIST of the team), so the game owns the unit, also in combat. Every button carries the same fixed map of mouse buttons to cure spells (`type1/spell1`, `type2/spell2`, `shift-type1`, ...), set out of combat; nothing picks a spell from aura data. The buttons are not SecureUnitButtonTemplate and not in ClickCastFrames, so Blizzard click bindings and Clique leave them alone.
- Colours use the game's defaults, not a custom colour curve, so no dispel-type numbers are needed (those are only documented by Decursive).
- Not done: the warlock Felhunter's Devour Magic (a pet spell; needs a check that a secure button can cast it).

## Forever API standard

Rules every addon change follows on WoW Forever (Interface 16001, 12.1 engine). Sources: warcraft.wiki.gg Patch 12.0.0 and Patch 1.60.1 API change notes (read 2026-12-02) and Blizzard's UI source, forever branch 1.60.1.

| ID | Area | Rule | Tier | Why | Source |
|---|---|---|---|---|---|
| S-1 | correctness | Never compare, do arithmetic on, tonumber or SetTexture a secret value; test with `issecretvalue` and show "unknown" instead | Mandatory | Lua error or blocked call | 12.0.0 notes Oct 1, Oct 27, Nov 4 |
| S-2 | correctness | Anchor HaploBox frames to UIParent or other HaploBox frames, never to Blizzard frames that can carry secret anchors or aspects (FrameStrata is a secret aspect on Forever) | Mandatory | Secret anchors propagate; position APIs become inaccessible to tainted code | 12.0.0 Oct 1; 1.60.1 Oct 8 |
| S-3 | correctness | Every comm path tolerates a refused addon send: `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted` reports the restriction and `SendAddonMessage` can return `AddOnMessageLockdown` (11). Replay or reissue only where the path's existing or explicitly designed semantics allow it, after rechecking sender/receiver context and expiry; one-shot messages are dropped, not replayed. The exact Forever trigger matrix (encounter, instance type) is an in-game question; only the Midnight notes describe it | Mandatory | Silent loss, or stale one-shot actions replayed into a changed group | forever UI source Blizzard_APIDocumentationGenerated/ChatInfoDocumentation.lua:11, :516; ChatConstantsDocumentation.lua:165; 12.0.0 notes Oct 1/Oct 11 (Midnight) |
| S-4 | correctness | Never store secret values in SavedVariables (they serialize to nil); profile export carries only plain settings | Mandatory | Data loss in profiles | 12.0.0 Nov 4/Nov 11 |
| S-5 | correctness | No combat log events; use the sanctioned APIs (C_DamageMeter, aura containers) | Mandatory | API absent | 12.0.0 Oct 1 |
| S-6 | correctness | Add tooltip content with TooltipDataProcessor.AddTooltipPostCall (addon calls go to separate insecure pre/post-call lists) and style with hooksecurefunc; never replace GameTooltip methods | Mandatory | Taint and broken tooltips | forever UI source Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua:15-26, :199; 12.0.0 notes Dec 10 (summary) |
| S-7 | quality | Check Blizzard behaviour in the forever UI source before relying on it (Settings, EditMode, GameTooltip, SharedXML) | Recommended | Memory and retail docs drift from Forever | wow-ui-source forever 1.60.1 |
| S-8 | correctness | Forever reskinned player, target, pet, ToT, focus frames and the minimap header in 1.60.1; skins that anchor to them adjust | Context-dependent (later plans) | Broken anchors | 1.60.1 Oct 16 |

## Healer frame: Mini Heal grown, not a second frame

The healer frame is the team frame's Mini Heal view, so it shares the secure header rows, click-casting registration, incoming heals and dispel colours instead of duplicating them. The view setting defaults to "by role": the main window always gets the main view, and in a small window the team's healer gets Mini Heal; a saved main or mini choice still wins. The view is applied on the existing layout path, so a role change in combat waits for combat to end.

The main window is the team's biggest game window by physical pixel area, not a fixed width, because monitors differ. Each toon adds its window area as the last stats field, and Profiles compares it with the areas of the team members in the party who are online. Reports from members who left or went offline are dropped and are not taken back from late messages. Alone, the window is the main window. A tie means no main window, and missing reports mean "waiting". In a raid with someone outside the team the stats go to the leader alone, so each toon also whispers its window size (V) to every other team member in the raid; a team-only raid has it in the stats. While the group is uncertain (a name not known yet) nothing is compared: the last main window stays so for at most 30 seconds, never across a change of the setting. A change sends MainWindowChanged; the team frame and the meters follow it, and a profile switch still waits for combat. A fixed width remains as a manual choice.

- Missing health: plain numbers out of combat; in combat the game's `UnitHealthMissing` goes straight to `SetFormattedText` (display only, never compared), falling back to the percent.
- Aggro: `UnitThreatSituation` 2 or 3 on `UNIT_THREAT_SITUATION_UPDATE`; nil or secret shows nothing.
- Pets: each secure row owns a pet child made out of combat (`useparent-unit` + `unitsuffix=pet`, so the game resolves the owner's pet at click time); a pet header shows them through `RegisterStateDriver`. Every row reserves a fixed pet strip in Mini Heal, so a summon or dismiss in combat never resizes anything. Its label and bar read the same owner token plus "pet".
- Visibility: with "Show the team frame" on auto, the frame shows on the leader and, while the view is by role, on the team's healer. Explicit show and hide still win.
- Pet bars use the game's own pet tokens (`pet`, `partypetN`, `raidpetN`, as `SecureButton_GetUnit` resolves them) and also accept the `party1pet` form in events. They refresh on `UNIT_PET` (the owner) and on the pet's own health and name events, always from the owner row's current token; with no pet there they clear. A pet bar shares its owner row's range fade instead of reading the pet's range (to be confirmed in game).
- The Mini Heal switches are profile settings, so they travel with profile sharing like the rest of the team frame.

## Click-casting: one writer per frame

HaploBox's click-casting (ClickCast.lua) binds HaploBox's own rows and pet bars, and Blizzard's unit frames while Clique is not loaded (setting `clickBlizzard`). Blizzard's frames get their defaults from SecureUnitButton_OnLoad as wildcard keys (`*type1` target, `*type2` menu), which CompactUnitFrame_SetUnit sets again on every unit change; HaploBox writes specific keys (`shift-type2`, ...), which the secure handler reads before wildcards, so the defaults are never touched. Each key's earlier value is saved per frame and put back when HaploBox lets go, only if the key still holds what HaploBox wrote (Clique loading later, or another writer, keeps its own value). Frames come from fixed names (player, pet, target, target of target, focus, Classic party frames), the party frame pool, the compact party and raid names, and a hook on CompactUnitFrame_SetUnit for frames set up later (exact name families only, never nameplates or forbidden frames); in combat they wait for the end of combat. For HaploBox's own frames: a secure frame must have one owner for its click attributes, so while the per-character list (`HaploBoxCharDB.clickBindings`) has at least one binding, HaploBox takes its frames out of `ClickCastFrames` (Clique's proxy then unregisters them and restores its attributes) before writing its own keys, and puts its `AnyUp` edge back. Only frames HaploBox itself listed are handed back, and only when the last binding goes: their keys are cleared, the plain left click targets again, and then they are listed for Clique. With an empty list nothing changes, so Clique users see no difference until they bind something.

- Out of combat only: an edit in combat is saved at once and applied in one pass at `PLAYER_REGEN_ENABLED`; a reload in combat applies there too.
- The settings editor is a "custom" item (Options.lua builds it from the part's own `build` function); it holds no saved setting of its own and edits the same list as `/hb click`.
- One entry per button and modifiers (the later one replaces the earlier): spell, macro, Target or Menu. The game suppresses the `target`, `menu` and `togglemenu` types on clicks that have no matching Blizzard interaction binding, so a Target on any other button and keys is written as the macro `/target [@mouseover,exists]` (nothing happens without a hovered unit). Rows and pet bars keep `type1 = target` and `*type2 = togglemenu` as their own defaults, so the game's default interaction bindings (left target, right menu), and any "Open Menu" the player sets in the game's Click Casting window, reach them. A Menu binding is written as our own type `hbmenu`: `PerformAction` (SecureTemplates.lua) runs an unknown type through `rawget(self, type)` as an insecure function, which the interaction check above does not cover, so it works on any button and keys. That function picks the menu the way the game's `togglemenu` does (party, self, pet, other pet, player, target) and calls the public `UnitPopup_OpenMenu`; a spell or macro binding of the game's on the same click still runs first.
- Binding from the spellbook (ClickBind.lua): one click target of ours over each castable spell on the open page (and Target and Menu tiles); the rest of the spellbook stays the game's. The spell is read again from its item frame at click time, because the game reuses item frames in place.
- Blizzard's click bindings are read with `C_ClickBindings.GetProfileInfo` and never changed. `SecureUnitButton_OnClick` runs a spell, macro or pet-action binding first, so HaploBox names those as winning; an interaction binding counts only when `GetEffectiveInteractionButton` turns the click into another button (the default left target and right menu map to themselves). Rows of type None are ignored. Modifiers are compared through `GetStringFromModifiers`; its wording in other locales is not yet checked in the game.

## Trade fill: one click, one stack

The conjurer's trade panel (Supplies.lua) never acts on its own. Each Give click re-checks the open trade (a session number bumped on every TRADE_SHOW and TRADE_CLOSED), the partner (name read at open, still a team member), the trade slots (amounts per kind from GetTradePlayerItemInfo; unreadable means no give) and the bag slot (item, count, lock) right before the pick-up. A cursor it did not fill is refused, never cleared. A split that does not show on the cursor at once blocks further gives until its bag slot is seen again with the same item and count, unlocked, and the cursor is empty, or the trade reopens; nothing is placed from a timer or an event. A placed stack blocks the next click until its state is observed: the trade slot shows that item and amount (counted), or the slot and cursor are empty and the same item is back, unlocked, in its bag slot (not placed). The state is read on every Give click, TRADE_PLAYER_ITEM_CHANGED for that slot and bag events; a failed read keeps the wait, and a new trade drops it. Slot 7 ("will not be traded") is never used.

Conjure buttons are secure action buttons under a SecureHandlerStateTemplate whose [combat] state clears and hides them inside the secure environment; leaving combat does nothing, so they come back only when Lua re-checks the open trade out of combat (PLAYER_REGEN_ENABLED, roster and team changes through HB.LayoutPartyFrame). Their rank is the highest known one whose item the partner's level can use. Amounts and item tables follow Water Dispenser (MIT).

## Hazard warnings: the client plays the sound

Hazards.lua never watches damage (there is no combat log, S-5). It registers C_UnitAuras.AddAuraSound for each hazard spell on "player" and, on the leader, on the party tokens held by team followers; the client plays the sound when that aura lands, also in combat. Registration only happens while the Combat, Encounter, ChallengeMode and PvPMatch restrictions are inactive; otherwise one refresh is owed and run on ADDON_RESTRICTION_STATE_CHANGED or PLAYER_REGEN_ENABLED. The Map restriction does not gate registration; a refusal while it is on is retried once when it ends. Each registration is kept under a key (unit, the follower's name for a party token, spell, trigger, sound). A refresh compares the keys wanted here and now with those held: unwanted ones are removed at once, even while restricted (RemoveAuraSound is not restricted), duplicates too, and missing ones are added only while allowed. So a new instance, a setting switched off or a token that no longer holds a team follower loses its sounds at once, while valid registrations (your own on a roster change) stay as they are. No team messages: the follower's addon gets no callback from the client sound and cannot read its own auras in combat. The sound must be a file path or file ID; sound kits are not accepted.

## Team list in the settings

The Team & roles page lists HaploBoxTeam.order for everyone; only the leader edits. Edits go through one Core function (`HB.EditTeam`): bound to the normalized name on the button (never a list index), the leader always stays, names are unique after normalizing, roles are kept, an Add re-reads the group at the confirming click, and the serialized `M|` must fit one 255-byte addon message. An edit changes this toon's team at once; others get it only with Send. Send uses the group channel only when every group member is in the team; otherwise one addon whisper per team member present (raids, mixed parties), so the names never reach outsiders. `M` is accepted as a whisper with the same checks as on the group channel (the sender is the leader it names and in my group; I am on the list); only the stored leader is applied without the consent popup. Every queued `M` is checked when it leaves: the serialized list still equals the current one, this toon still leads, and a whisper's recipient is still in the group and on the team. The "changed since it was last sent" mark compares the current list with the last one that went out (`HaploBoxTeam.sentWire`). A removed character is not told.
