# 09 - Social: guild bank, guild view, friends, calendar, channels

## Goal
Own windows for the guild bank, a guild view (roster read-only, news, log, benefits), friends with Quick Join, the calendar (month view and replies first) and the text channels.

## Integration analysis
- **Guild bank:** uses the item slot kit (04.2) and Bags' item rules. ContainerFrame.lua reads GuildBankFrame for deposits by right-click.
- **Friends:** on the owner's client the game takes the SocialUI path (00.10, D004); 09 replaces that path. When the game selects the original FriendsFrame, it and its existing skin stay available.
- **Restricted calls:** add friend, B.net status, Who, AddEvent and UpdateEvent run only from our own button's OnClick.
- **Keep skinned:** the communities window stays skinned (D002); our guild view sits beside it.
- **Risks:** PM-1, PM-3, PM-4.

## Boxes
- [ ] **09.1** (agent) Guild bank window: tabs, slots, deposit and withdraw, money, logs, tab text. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **09.2** (agent) Guild view: roster (read-only), news, event log, benefits. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **09.3** (agent) Friends window with Quick Join: WoW and B.net friends, requests, ignore and block, invites, B.net status. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **09.4** (agent) Calendar: month view, holidays, lockouts, events, replies; event authoring later. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **09.5** (agent) Channels: text channels, roster, join and leave; voice stays with the game. For each window: a parity list from the game's source (every feature in its research row) first, each item built or named "game window only" in the README (PM-4); its own switch, off in code; its Window look spec, or its page entries in a shared spec, retired by plan §6.29 in the same change, with their contract paths and tests (PM-5); every game name it reads pinned in contracts.json.
- [ ] **09.6** (product-owner) In game: each window opens as ours and works. No taint (manual-actions.md 09.6).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix), with the PM-* calibration for this subject
- [ ] Verdict is `CLOSE`

## Progress log
- 2026-12-12, 0: subject drafted.
