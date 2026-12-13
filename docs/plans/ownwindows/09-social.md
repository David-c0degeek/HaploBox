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
- 2026-12-13, 1, 09.1 slice 1: the parity list from Blizzard_GuildBankUI Mainline (an Explore pass: the grid, clicks, tabs, title and access, money, deposit and withdraw, search, emblem, logs, tab info, buying a tab, the icon editor, the outside readers in ContainerFrame and ItemUtil). OwnGuildBank.lua (switch owGuildBank, kind "interaction" for Enum.PlayerInteractionType.GuildBanker): tabs, the 98-slot grid in the game's places with every item action in GuildBankItemButtonMixin:OnClick's order, the split picker pinned to the visit, tab, slot and access it was opened on (Codex), the game's item search, the title, access and withdrawals left, the money and the withdraw limit, Deposit and Withdraw through HB.UI.Ask's new money question (checked again at the answer, Codex), the emblem. The GuildBankFrame Window look spec, its addon entry, contract paths and test retired (§6.29). README names the game-window-only items (tab name and icon, the coins pick-up) and what the bags lose. Slice 2: the logs, the tab info text, buying a tab. Tests: test_own_guild_bank.lua (11), the money question in test_profileshare.lua.
