# Blizzard policy and mixed-group review

Tracks issues #3 (policy review) and #7 (mixed groups). Reviewed 2026-11-16
against the code after the death-control and mixed-group loot changes.

This is an inventory and a record of decisions. It is not a claim that Blizzard
approved anything. The policy in question is Blizzard's May 2021 statement on
input broadcasting and multiboxing:
<https://us.forums.blizzard.com/en/wow/t/policy-update-for-input-broadcasting-may-2021/956613>.
It forbids software or hardware that mirrors input across accounts, and
mechanisms that automate or streamline multiboxing. Being possible through the
Lua API does not make something allowed.

## Ground rules for new work

- No input broadcasting, key forwarding or injected input, in HaploBox or in
  HaploBox Desk (`desk/`, formerly WoWWindowKit). A switch key that also sends a game or leader command is a
  separate proposal and is not approved by this review.
- No bypass of client restrictions: no simulated hover, minimap sweeps, memory
  or pixel reading, and no in-combat rewriting of protected actions.
- A new mechanism whose status under the policy is unclear stays unbuilt, or off,
  until the owner decides. Look for a manual alternative first.
- Being able to switch something off is not evidence that it is allowed.

## Client evidence

`HaploBox.toc` declares `## Interface: 16001` (WoW Forever only). That is a
load declaration, not verification.

- Offline: every Lua file compiles under Lua 5.1, and `tests/run.py` runs the
  behaviour tests against stubbed APIs. The stubs model what the code expects,
  not what a client does.
- In game: earlier releases were built against WoW Forever. Nothing in this
  review was checked live.
- API use is feature-detected (`C_PartyInfo.SetLootMethod`, `SetLootMethod`,
  `GetLootMethod`, `UnitIsGhost`, taxi and quest-log APIs). A missing API means
  the feature does nothing and says so. Whether an API is protected says
  nothing about whether its use is allowed by policy.

## Owner decisions

- **Leader-triggered follower actions** (Release team, Rezz team, following the
  leader's flight): accepted by the owner on 2026-11-16 as established multibox
  addon behaviour ("multiple addons have had this for years"). They stay on by
  default. The owner confirmed this again on 2026-12-19 for every leader-triggered
  follower action listed below (Release and Rezz team, following flights, abandoning a
  quest on the team, the escort Yes for the team). Each still needs a click by the leader, and each follower acts only
  on a message from its own stored leader. Blizzard has not ruled on these
  specifically; the owner's acceptance is the basis, not an official statement.
- **Abandoning a quest on the team**: requested by the owner on 2026-11-16, in the
  same category. It needs the leader's own abandon and a Yes in the popup; No does
  nothing on the followers. From the quest log's row menu (Abandon on the team) it is
  one question naming the quest, the items it takes away and the team; Yes abandons
  it on the leader, and the followers are asked only once the quest is gone from the
  leader's log, under the same lead.

## Feature inventory

"Client" is where the action happens. "Input" says whose click or key starts it.
Mixed group: what changes when someone outside the team is in the group.

| Feature | Trigger | Action, client | Input | Mixed group | Status |
| --- | --- | --- | --- | --- | --- |
| Accept invite | Party invite from the stored leader | `AcceptGroup` on the follower | Leader invites | Only the stored leader's invites | Common addon behaviour; kept |
| Share accepted quests | This toon accepts a quest (`QUEST_ACCEPTED`), not one QuestieDB knows starts for the whole group | `QuestLogPushQuest` to the whole group | This toon accepts the quest | Shares go to everyone in the group, outsiders included (Blizzard's own share); outsiders' auto-accept is their choice | Leader only by default (`autoShareQuests`); kept |
| Accept shared quest | The leader shares a quest, not one QuestieDB knows starts for the whole group | `AcceptQuest` on the follower | Team member shares | Shares from outsiders are not accepted | Kept |
| Pick up and hand in NPC quests | This toon talks to a quest NPC (`QUEST_GREETING`, `GOSSIP_SHOW`, `QUEST_DETAIL`, `QUEST_PROGRESS`, `QUEST_COMPLETE`) | `AcceptQuest` for an offer QuestieDB knows does not start for the group, or whose flags it does not know but whose starter hands an item over (owner, 2026-12-10); a finished quest selected, `CompleteQuest`, and `GetQuestReward` only with one reward or none and no money to pay | This toon's own NPC visit; Shift held skips; pickup and hand-in also act while Zygor is loaded (owner, 2026-12-10) | Not affected; a reward choice is always the player's | Single client; on by default (`pickupQuests`, `turnInQuests`; owner, 2026-12-10) |
| Role check answer | Game role check | Answer with the stored team role | Group finder | Not affected | Kept |
| Party role icon | Team change, roster change | Set own role | None (own state only) | Not affected | Kept |
| Free-for-all loot | Roster or team change, `/hb ffa` | Loot method, leader | Roster change; `/hb ffa` | Switches free for all to group loot, unless the leader picked free for all by hand; `/hb ffa` warns | Changed for #7 |
| Delete cheapest item | This toon's own click on a row's **Delete** button | `PickupContainerItem` and `DeleteCursorItem` for that one stack in this toon's bags | The click itself; the window opening by itself (full bags while looting, a trade) deletes nothing | Not affected | Single client; off by default (module `cheapest`) |
| Faster auto loot | This toon's loot is ready with auto loot applying (`LOOT_READY`) | `LootSlot` for each slot of this toon's own loot | This toon opens the loot (its own click or key) | Not affected; the bind-on-pickup and roll prompts stay unless **Confirm bind-on-pickup loot and rolls** is on (below) | Single client; on by default (`fasterLoot`) |
| Confirm bind-on-pickup loot and rolls | The game asks (`LOOT_BIND_CONFIRM`, `CONFIRM_LOOT_ROLL`) raised by this toon's own click in the same frame: an item clicked in the game's loot window (`LootFrame.ItemLooted`), a click on the game's roll buttons, or HaploBox's faster loot pass on this toon's own auto loot; a slot only in the same loot window | `ConfirmLootSlot` or `ConfirmLootRoll` with the same roll kind on this toon | This toon's own loot click, auto loot or roll click; Shift held skips; any other prompt is left to the player | Not affected | Single client; off by default (`lootConfirm`); the sell and mail prompts stay (owner, 2026-12-07) |
| Sell grey items, repair | This toon opens a vendor (`MERCHANT_SHOW`) | `C_Container.UseContainerItem` for this toon's grey items with a price, `RepairAllItems` (guild funds first) | This toon's own vendor click; Shift held skips | Not affected | Single client; off by default (module `vendor`) |
| Accept summon | A summon to this toon (`CONFIRM_SUMMON`) | `C_SummonInfo.ConfirmSummon` once out of combat and able to teleport | Whoever summons (as Leatrix Plus) | Summons from anyone are accepted | Single client; off by default (`autoSummon`) |
| Train all | This toon's click on **Train all** at a trainer | `BuyTrainerService` for each available skill it can afford | The click | Not affected | Single client; module `vendor` |
| Leave with leader | Leader leaves the group | `LeaveParty` on the follower | Leader leaves | Only when the stored leader leaves | Off by default; kept |
| Follow flights | Leader takes a flight (`P`) | `TakeTaxiNode` on the follower, once its flight map is open | Leader's flight; follower opens its map | Only from the stored leader | Owner decision: kept |
| Release / Rezz team | Leader clicks the buttons (`D`) | `RepopMe`, `AcceptResurrect`, `RetrieveCorpse` on the follower | Leader's click | Only from the stored leader | Owner decision: kept |
| Team offer / sync | `/hb team`, Send team, options button | Team list on every toon | Leader's click; followers accept a new leader in a popup | New members need a confirmation popup on the leader | Changed for #7 |
| Follow, focus, errors | Local events | Group addon messages | None | Outsiders' messages ignored; outsiders with addon tools can read them | Kept; see privacy |
| Stats (level, XP, gold, bags, ammo) | Local events | Group addon message in a team-only group | None | Every team toon (the leader too) whispers them to each team member in the party, never the outsider; an unsure roster: followers to the leader only | Changed 2026-11-17 (owner decision: an outsider changes only the loot) |
| Whisper forwarding | Whisper from outside the team | Addon whisper to the leader | Stranger whispers | Not affected (addon whisper, never the group); only while this toon is in the team and the leader is in the group, checked again when it goes out (owner, 2026-12-19) | Kept |
| Error reports | The follower's own new Lua errors, blocked actions and warnings | A line in the leader's error window | Nothing: display only | Addon whisper to the leader only, both ends on the team roster; the kind, the addon folder and file:line from the client's stack (or the blocked function's name), never the message, stack or locals | Kept |
| Reply relay | Leader replies (`Y`) | Chat whisper from the follower to the stranger | Leader types the reply | Only from the stored leader, while it is in the group | Kept; chat, not gameplay |
| HoTs, buff watch, aura windows | Unit aura events, 1 s timer | Display only | None | Game data about group members | Display only; restricted data shows unknown |
| Buff watch: click to cast | The player's own click on a watch icon | Casts that buff (the rank this toon knows) on that member, on this client only | One click, one cast | Out of combat only: the buttons are cleared and hidden by the game as combat starts, and cleared on any group change until set again | Owner decision 2026-12-18: single-client click-casting like the team rows' own; nothing reaches another toon |
| Incoming heals, cast bars, mana timer | Unit events | Display on the team frame only | None | Game data about group members, as Blizzard's own frames show it | Display only; secret values never computed with |
| Team heal announcements | The healer's own heal cast and the spell's description (no combat log: WoW Forever forbids it to addons) | Display of the estimate on the team frame | None | Group channel only in a team-only group; with someone outside the team, a whisper to each team member; while the roster is uncertain, the leader alone; none in raids; the client's API wins where it exists | Not yet checked in the game |
| Team list from the settings | The leader presses Send under Team & roles | Each team toon's team, order and roles (as the team message from /hb team) | None: information only; a new leader still needs each follower's consent popup | Party channel when every group member is in the team; else a whisper to each team member in the group, never to others | Team names and roles |
| Send profiles | A team toon clicks Send profiles to the team | That account's profiles (all settings) and the roles using them, on the other team accounts | The receiver's Accept in a popup naming sender and changes | Whisper to team members in the group only; the receiver checks the sender at arrival and at Accept, can turn it off and undo | Settings only; no gameplay |
| Escort: Yes for the team | The leader accepts a quest that starts for the whole group (its own click) | Each follower with the switch on says Yes to the game's prompt to join that quest | Accepts the escort on followers (ConfirmAcceptQuest) | Only a prompt open now, started by the stored leader, for the quest the leader names, ask and prompt within 5 seconds of each other, once per prompt; leader-triggered remote action the owner asked for (Questing plan D021, 2026-12-17); a refusal by the game is said and left to the follower's click | Off by default |
| Abandon quest on team | Leader abandons a quest, then confirms a popup; or picks Abandon on the team in the quest log's row menu and confirms one question | Followers abandon the same quest | Leader's Yes | Followers act only on their stored leader's message, only for a quest they have; follower setting turns it off | Owner-requested 2026-11-16 |
| Take over as leader | A key press, a click on the Lead button or /hb lead on the new leader | The leader name on every toon with the same team | That toon's own press | Sender must be a team member in the group with the same team; newest wins; roles and order unchanged. The old crown holder then passes the party lead to it (`C_PartyInfo.PromoteToLeader` on its party token, also with someone outside the team in the party; in combat when combat ends; if refused, a prompt to do it by hand) | Leader name and party lead |
| Follow / assist keys | The player's key press, or /click HaploBoxAssistLeader in the player's own macro | /follow or assist by name | The player's own press | Set out of combat; nothing solo or in raids; an outsider changes nothing (only team members count, the toon itself must be in the team); on the leader only Follow healer (follows the healer) | Never pressed by HaploBox |
| Gathering nodes | The player's own hover over a node on the minimap or in the world, or own gathering | A marker on the leader's minimap (a world hover at the follower's own position, marked as approximate) | Nothing: display only | Reads the game's tooltip only while the player's cursor is on it, never secret text (WoW Forever's minimap tooltip is secret, so not read); no cursor movement, scanning, pixels or memory; whisper to the leader only | Turned off for now (owner, 2026-11-17): the module is off by default and can be switched on under Settings > Modules; not yet checked in the game |
| Finder switch | The player's own switch (off by default), with both Find Herbs and Find Minerals known | The minimap tracking swaps between the two finders every 5 seconds | Casts the other finder (C_Minimap.SetTracking; a global cooldown) on this client only | Waits in combat, indoors, while standing still, on a taxi, dead or casting; sends nothing, reads nothing from the minimap; owner ruling D009 (World plan, 2026-12-17): allowed in game | Kept; off with the gathering part or its own switch |
| Remembered gathering places | The player's own successful Herb Gathering or Mining | Small icons on every team toon's minimap and world map where the team gathered | Nothing: display only | Addon whisper to each team member in the group, both ends on the team roster, checked again when it goes out; only gathers (never a hover or the minimap) | Kept; off with the gathering part or its own switch |
| Unknown minimap icons (opt-in, off by default) | The player's own hover over a minimap icon whose tooltip text the client marks secret | A "?" marker at that spot on the leader's minimap | Nothing: display only | Uses only whether the text is secret (`issecretvalue`) and the player's own cursor position on the minimap; the text itself is never read, compared, stored or sent; whisper to the leader only; one per follower per 15 s, at most 3 shown, 2 minutes, cleared when the leader is within 25 yards | Owner decision: allowed as an opt-in; off with the nodes module for now |
| Assist-or-cast spells | The player's own key press on their own macro (`/click HaploBoxAssist <spell>`, `/click HaploBoxHelp <spell>`) | Cast at the leader's target, or a heal or buff on the leader (no mouseover) | The player's own press | Opt-in (saved); normal casts in solo, raid and on the leader; someone outside the team changes nothing (the toon itself must be in the team); secure code disarms damage on any group change in combat; no macro edits | Not yet checked in the game |
| Spell macro picker | The player drags a learned spell from `/hb macros` | Creates or picks up a character macro for the selected targeting mode | The player places and presses the macro | Creates macros out of combat, preserves existing macro bodies, and leaves action bar placement to the player. Heal tank targets one accepted HaploBox party member with the Tank role by name, chosen out of combat, and otherwise casts as a normal cast. | Live party test pending |
| Send bars, keys and macros | A team toon picks a team member in the group and clicks Send in the bars, keys and macros window (`L`) | That toon's action bars, key bindings and macros on the receiver, with a backup | The receiver's Accept in a popup naming the sender and what changes; never in combat; Undo puts it back | Addon whisper to that one team member in the group, checked again as each piece goes out; the receiver checks the sender at arrival and at Accept and can turn taking them off | Settings only; module `loadout`, off by default |
| Desk: cursor put back after a swap | A WoW client moves the cursor while a swap moves its windows, within that second, with no mouse input from the player | `SetCursorPos` back to where the cursor stood, on the desktop only | The player's swap key; no click, key or input reaches any client | Not affected | Undoes the client's own side effect; owner decision in docs/roadmap.md |
| Streamer mode on the followers | The leader's own click or key (`Sm`) | The clean screen on or off on each follower in the group | The leader's click | Group channel; only from the stored leader; in combat it waits for combat to end | Display only; module `streamer`, off by default |
| Guide step on the followers | The leader's guide moves to another step (`O`) | The leader's step shown first in each follower's guide | None | Group channel; only from the stored leader in the group | Display only; module `guides`, off by default |
| Team quest state | A follower's quest log changes; the leader asks (`U`) | Each follower's quests and progress in the leader's quest views | None | Addon whisper to the leader only; the leader's question goes to the group | Display only; module `teamquests`, on by default |
| Quest tracker hiding | Option | Hide Blizzard's tracker | None | Not affected | Kept |
| Trade fill (conjurer) | A trade with a team member opens (`TRADE_SHOW`), or a Give click | Conjured water, food or a healthstone put into that one trade window, on this client only; the trade is accepted by the player's own click | The trade opening; Give clicks | Only with team members in the group; never in combat | Owner decision 2026-12-03: single-client convenience like Water Dispenser's; the one-click rule is about acting across toons; kept |

Built offline but not yet checked in the game: leader handover and role keys
(#4), node sharing (#5) and assist-or-cast spells (#8). Each is listed above and
stays unproven until the in-game checks in docs/design-notes.md pass; their
issues stay open until then. UI-only work (#6, #9 to #14) does not depend on these decisions.

## Trusted roster (#7)

- The team is the stored leader plus the team list. A stored role alone no
  longer makes a name part of the team.
- Building the team from the group names every member who is not on the team
  yet in a popup on the leader. The popup is tied to the group it showed: if
  the group changes before the click, nobody is added.
- A follower takes a team only from its stored leader; a different leader needs
  the follower's own Accept (unchanged since 0.9.0).

## Loot (#7)

- The group is "team", "mixed" or "uncertain" (a name still shows as Unknown, or
  the member count does not match the units). This is worked out again on every
  roster change, team change and delayed check, by name, not by group size, so
  a same-size replacement is caught.
- Team: free for all, once per new roster or team. A method picked by hand stays
  until the group or team changes.
- Mixed: free for all becomes group loot, unless the leader picked the method by
  hand (owner decision, 2026-11-16: "if I set it myself HaploBox shouldn't
  overwrite"). By hand means `/hb ffa`, or a change in Blizzard's menu after a
  HaploBox change had taken effect; a request the server has not applied yet
  does not count. `/hb ffa` with outsiders present works and warns.
- The by-hand choice lasts until the group ends or a new team-only roster forms.
- Uncertain: nothing changes; it looks again every 2 seconds, up to 15 times, and
  again on the next roster change.
- Only the HaploBox leader who is also the group leader acts. The result is read
  back: "set", "could not set (it is ...)" or "cannot show whether it changed".

## Privacy in mixed groups

Group addon messages (follow state, focus target, cast errors, flight
destinations) go to the party channel. Outsiders cannot control a toon with them,
but anyone with an addon that listens to the HaploBox prefix can read them.
Whispers and replies already go by addon whisper only.

Owner decision (2026-11-17, superseding the earlier mixed-group limits): someone
outside the team in the party changes only the loot. Everything else works as in
a team-only party, for team members only.

Stats (level, XP, gold, bag space) and incoming heals: while someone outside the
team is in the party, every team toon sends them by addon whisper to each team
member in the party, never to the outsider and never on the party channel. While
the roster is not certain yet, a follower sends stats to the leader alone. A copy
that waits in the send queue is checked again when it goes out (still mixed,
recipient still in the team and in the party), so a change drops it. A heal stop
for a start that went to the party goes by whisper to each team member once
someone else is in the party. Receivers accept these only from team members in
their group. Other group messages listed above (follow state, focus target, cast
errors, flights, handovers) still use the party channel.

## Tests

`tests/test_loot.lua` covers outsiders joining, same-size replacement, unknown
names, delayed checks, missing authority, refused and unsupported loot APIs,
`/hb ffa`, role-only names, the confirmation popup and cross-realm name forms.
`tests/test_protocol.lua` covers sender checks per message kind.

## Still needs the game

- Loot changes and read-back on Forever (16001).
- Cross-realm names (#1): run `/hb who` on two connected realms and watch
  `/hb debug` for `ignored ... from` lines.
