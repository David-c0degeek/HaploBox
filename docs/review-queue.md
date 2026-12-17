# Review queue

Commits made while every pair reviewer was out on quota (agy until 2026-12-23, codex and codex-b until 2026-12-19). Each entry lists what to review; the owner authorized solo work on 2026-12-17 on condition that every change is logged here. A reviewer checks each entry against its commit, records the verdict in the entry, and findings are fixed in follow-up commits. The file is removed once every entry has a verdict.

Checks named in an entry ran on the committed bytes: `python tests/run.py` (lint with zero warnings, Blizzard pin check, behaviour tests).

## 1. Guide arrow: travel time after the distance

- Files: Widgets.lua, GuideArrow.lua, tests/test_guidearrow.lua, .luacheckrc, docs/code-rules.md, README.md
- What: `UI.PaintArrow` takes a speed (yards per second) and appends `HB.MinSec(ceil(yards / speed))` to the distance. GuideArrow passes the player's current speed while moving, else the run speed (both from `GetUnitSpeed`, which includes the mount); an unreadable (secret) or refused value shows no time. No time on arrival, while flying on a taxi, or when the place is in another zone.
- Checks: 1950/1950, lint 0 warnings. Mutation "always use the run speed" is caught by the test.
- Was prepared as pair unit 60; its REVIEW_REQUEST never went out because agy's quota ran out first.
- Verdict: pending

## 2. Guild window: the Info tab without the parchment

- Files: Skins/Communities.lua, tests/test_skins.lua
- What: `GuildDetailsFrame.Info` and `GuildDetailsFrame.News` are stripped (their parchment, header strips and the metal bars between the sections faded; labels and the edit links stay) and get the same "footer" backdrop as the chat and member areas. Source: Blizzard_Communities/GuildInfo.xml (CommunitiesGuildInfoFrameTemplate) and GuildNews.xml (CommunitiesGuildNewsFrameTemplate): every texture there is unnamed art in the frame's own layers.
- Checks: 1950/1950, lint 0 warnings. Mutations "Info/News not stripped" and "no backdrop" both caught.
- Open: the challenge rows (`Challenges`) are not in the Forever guild UI's layout; untouched.
- Verdict: pending
