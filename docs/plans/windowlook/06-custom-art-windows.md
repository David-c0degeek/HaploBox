# 06 - Custom-Art Windows

## Goal
Skinned (D002): AchievementFrame, CalendarFrame, GuildBankFrame, CommunitiesGuildLogFrame, the vanilla group finder (LFGParentFrame, the one Forever shows: 00.10), TaxiFrame, GuildControlUI and GameMenuFrame each get their own art list.

## Integration analysis
Seeds (research §1, §2.5): each window has its own named art; Minimap.lua toggles the game menu; Gossip opens the flight master's window (its map canvas is left alone).

## Boxes
- [ ] **06.1** (agent) Each window with its own spec, contracts and tests.
- [ ] **06.2** (product-owner) In game: each chosen window looks right and works.

## Hindsight checkpoint
- [ ] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [ ] Captain Hindsight review recorded (Keep / Fix before closing / Record / Risk / Verdict; prompt in the plan appendix)
- [ ] Verdict is `CLOSE`

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-11, 1, 06.1 (part): TaxiFrame joins the trade group (BasicFrameTemplateWithInset: Bg, TitleBg, streaks and the 8 frame pieces required, the 8 inset edge pieces optional; InsetBg kept, since TaxiFrame_OnShow draws the route map on it) and CommunitiesGuildLogFrame the social group (TranslucentFrameTemplate: Bg and 8 dialog-border pieces; its title and text Close button by global name; its scroll bar; the log's black box kept; the X shares the Close button's name and has no key, so it keeps the game's look). WindowSkin: spec.title is found like a control (key path, else global name). Tests: test_window_skin +1 (global title skinned and put back; a key path wins over a same-named global), test_window_look +2 (taxi: frame and inset edge faded, map kept, off; guild log: frame, global title, Close button, scroll bar, box kept, off). Contracts: the basic and translucent template chains, TaxiFrame, TaxiFrame_OnShow, CommunitiesGuildLogFrame. In game (06.2): the guild log's Close button is the one skinned.
- 2026-12-11, 2, 06.1 (part): GuildControlUI joins the social group on its addon's load (TranslucentFrameTemplate pieces required; its top strip and divider, which have only global names, through the new spec.globalart field, read from the global table only, so a key path never falls back to a same-named global: BankFrame's optional Background and the console's global Background stay apart); title by global name, close, five drop-downs, three panel buttons, the bank tab scroll bar; the rank rows' square buttons, check boxes, permission boxes and the inset stay. Tests: test_window_skin +1 (globalart faded and put back; a missing required Bg with a global Bg still refuses the window; a missing optional Background leaves the global alone), test_window_look +1 (on the addon's load: frame, strip, divider, title, button, scroll bar; off). Contracts: GuildControlUI, its three global names, HorizontalBarTemplate.
- 2026-12-11, 3, 06.1 (part): GuildBankFrame joins the trade group on its addon's load, also while the bags part owns the personal bank (BasicFrameTemplate pieces required; its sixteen Outer/Inner vault edges by globalart; the marble backdrop and tab name/limit borders optional; title, close, four panel tabs, four panel buttons, the log and info scroll bars, the search box). Kept: slot backdrops, the black fill behind them, the guild emblem and portrait, the bank tab icons, the money frame's thin edge, the icon popup. Test: test_window_look +1 (addon load with the bags part on: frame, edges, vault art, title, tab, button, scroll bar, search box; fill and slot backdrop kept; off). Contracts: GuildBankFrame, GuildBankFrameTabTemplate, GuildBankFrameTabMixin:OnClick, BagSearchBoxTemplate, GuildBankFrameColumnTemplate and the sixteen edge names.
