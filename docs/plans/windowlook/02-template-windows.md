# 02 - Template Windows

## Goal
The windows the shared panel spec fits as is, in the HaploBox look: FriendsFrame, SocialUIFrame (Forever's friends window), GameMenuFrame, CommunitiesFrame (guild and communities; its right-side tabs wait for subject 05), ChannelFrame, RaidParentFrame, MailFrame and OpenMailFrame, MerchantFrame, TradeFrame, PetitionFrame, GuildRegistrarFrame, TabardFrame, ItemTextFrame, DressUpFrame, AddonList, PetStableFrame, BankFrame (only while Bags is off, D002). PVEFrame is not what Forever shows (00.10: the vanilla style group finder, subject 06).

## Integration analysis
Seeds (research §1, §3): Bags parks BankFrame while the bag window is on; Supplies anchors a panel to TradeFrame; Vendor works on the merchant without changing the frame; FriendsFrame's Who tab opens the group finder on Forever; CommunitiesFrame's secure add dialogs are left alone, and its guild log is a custom-art window (subject 06). Controls (buttons, close button, tabs, scroll bars) shipped first under D004, so each group lands with its controls listed.

## Boxes
- [x] **02.1** (agent) Each window in its group with its spec and contracts, CommunitiesFrame included; ItemTextFrame and OpenMailFrame keep their parchment (00.10). Tests per group: skinned once, all or nothing on a missing part, the bank left alone while Bags is on.
- [x] **02.2** (agent) README and code-rules updated.
- [ ] **02.3** (product-owner) In game: each window looks right, works in and out of combat, no new blocked action or taint compared with the same attempt unskinned (a refusal the game gives anyway is expected).

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-11, 1, 02.1 (first group): the "Merchants, mail, trade and the bank" group (windowLookTrade, off): MailFrame, OpenMailFrame, MerchantFrame, TradeFrame, PetitionFrame and GuildRegistrarFrame (parchment Bg kept), TabardFrame, ItemTextFrame, BankFrame (backdrop and BankPanel edge faded; skipped while the bags part is on), PetStableFrame, each with its buttons, tabs and scroll bars from the Forever source (camelot of mainline; research report in the unit's review). WindowLook: a panel() spec builder and KEEP_BG art shared with the quest popup; a window def may carry skip(). Tests: trade group off by default, on, parchments kept, live switch beside the quest group; the bank while Bags owns it. Contract window-look lists the new globals.
- 2026-12-11, 2, 02.1 (rest): the "friends, guild and communities, chat channels, raid" group (windowLookSocial): FriendsFrame, RaidParentFrame (the raid list's controls listed here only: it moves into the friends window), ChannelFrame (its two side insets faded; load-on-demand table), CommunitiesFrame (load-on-demand table; side tabs, maximize button, club finder and the secure add dialogs left alone); the "dressing room and add-on list" group (windowLookSystem): DressUpFrame (model backdrop kept), AddonList (its red three-slice buttons wait). Tests: both groups off by default, each its own live switch; Communities skinned when it loads later. Contract window-look lists the new globals.
- 2026-12-11, 3, 02.1 (owner results): the owner's friends window is Forever's social window SocialUIFrame (Blizzard_SocialUI), not FriendsFrame: added to the social group with its four lists' red action buttons and scroll bars, the broadcast and block-list buttons (side tabs, drop-downs and the battle.net bar wait for subject 05); the guild window's Invite Member button; the add-on list's four red buttons; the game menu (GameMenuFrame: dialog border and header, title, pooled red buttons) joins the system group, renamed "dressing room, add-on list and game menu". Tests: test_window_look social/system test extended. Contract window-look lists SocialUIFrame and GameMenuFrame.
- 2026-12-12, 4, 02.1 02.2 ticked: every template window of the goal has its spec, contracts and tests (slices 1-3), README and code-rules carry them. Left: the owner check 02.3 and the hindsight checkpoint.
