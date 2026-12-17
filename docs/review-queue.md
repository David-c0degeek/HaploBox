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
- Not touched: the challenge rows are child frames; their check textures keep the game's look.
- Verdict: pending

## 3. Streamer mode (new part, off by default)

- Files: Streamer.lua (new), HaploBox.toc, .luacheckrc (binding names), Core.lua (message kind Sm, policy "leader"; two binding names), Bindings.xml, README.md, tests/test_streamer.lua (new), tests/stubs.lua (GetChildren, GetScale), tests/blizzard/contracts.json (streamer-kept), pins.json, pinned.txt
- Owner's design (2026-12-16/17): each toon its own key; the leader's key toggles the team; hides everything, the game's UI included; keeps unit frames, action bars, enemy nameplates, team frame, decurse bar and cast bars; starts normal at every login and /reload. Owner then asked (2026-12-17) that the game's questions stay too: StaticPopup1-4 (resurrect, summon, trade, invites), ReadyCheckFrame, LFGDungeonReadyPopup.
- How: UIParent:Hide() (what the game's TOGGLEUI binding does through SetUIVisibility, without hiding nameplates). The kept frames, UIParent's direct children found by global name (forbidden ones skipped), are moved with SetParent to a parentless holder that covers UIParent at UIParent's scale (refitted on UI_SCALE_CHANGED and DISPLAY_SIZE_CHANGED), keeping their frame level, and moved back on the way out. Hide and SetParent on protected frames are refused in combat, so a press in combat goes through HB.AfterCombat; a second press in combat cancels it. The leader's team key sends Sm|1 or Sm|0 to the group; only the leader's message is accepted (policy "leader"); the leader's own screen is not touched. Nothing saved.
- Checks: 1958/1958, lint 190 files 0 warnings, Blizzard check ok. Mutations caught: a dialog not kept, the frame level not restored, no combat wait, any team toon accepted as sender, no rescale on UI_SCALE_CHANGED, the team key also switching the leader, frames not moved back.
- To check in the game (not provable outside it): nameplates stay with UIParent hidden; the kept protected frames (unit buttons, action bars, decurse and team headers) keep working from the holder, key bindings included; whether the game shows UIParent again by itself (cinematics, loading screens); whether the StaticPopup frames really are UIParent's children on Forever (the XML gives no parent; if they are not, they already stay shown and nothing changes).
- Review questions: is a name list the right way to choose kept frames, or should each part register its frames; should the team key also switch the leader.
- Verdict: pending
