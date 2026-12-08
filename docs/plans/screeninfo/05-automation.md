# 05 - Vendor, Summon, Loot And Trainer Automation

## Goal
Sell junk, repair (guild funds first when allowed), accept a summon out of combat, no loot warnings and a train-all button, each its own switch with a modifier key to skip, like Leatrix Plus (ideas only).

## Integration analysis
- Existing: Death.lua (resurrection), Quests.lua (quest dialogs), Core.lua:1301 (invites) show the house style for auto-accepts; Bags.lua:905 already listens to MERCHANT_SHOW; Cheapest.lua knows bag items; compliance.md rows for single-client automation.
- Preserve: Faster Loot, the bag window at merchants, the delete-cheapest flow.
- Reuse: Items/Bags item info helpers for quality and value; the Shift-skips convention.
- Integration point: one new Vendor.lua module (merchant, trainer) and the loot confirms next to Faster Loot in Loot.lua's single-client part, summon next to resurrection in Death.lua's style (decided at 05.1 by where each fits best; no new parallel helpers).
- References: Leatrix Plus behaviour (ideas only); D004, D009.

## Boxes
- [x] **05.0** (product-owner) Decide whether HaploBox also confirms the sell prompt that ends an item's trade window (CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL) and the mail prompt that ends an item's refund (CONFIRM_MAIL_ITEM_UNREFUNDABLE); off until then. Owner 2026-12-07: "Loot and rolls only" (both keep asking).
- [x] **05.1** (agent) Merchant: sell grey items (a keep list), repair with guild funds first; a summary line; Shift skips; tests.
- [x] **05.2** (agent) Accept summon (not in combat, `CanTeleport`), train all at trainers, and the loot prompts as D004: LOOT_BIND and CONFIRM_LOOT_ROLL confirmed only for the slot or roll id this toon's own loot or roll click started; tests that a stale prompt (no open loot, an id the player did not act on) and Shift held are left to the player; the sell and mail prompts keep asking (05.0); docs/compliance.md row added.
- [x] **05.3** (product-owner) In game: a vendor visit sells junk and repairs; a summon is accepted; bind-on-pickup loot and rolls confirm after the click, Shift still asks; train all learns every available skill (with several skills at once, also after the trainer's list or filter changes).

## Hindsight checkpoint
- [x] Sweep of what this subject added or changed for dead code and duplicate logic (`cleanup-audit`, touched-files scope; caller searches repo-wide), each finding fixed or triaged
- [x] Captain Hindsight review recorded (sections: Keep / Fix before closing / Record / Risk / Verdict — prompt in the plan appendix)
- [x] Verdict is `CLOSE`

**Keep:** junk sold at a pace that stops on a closed vendor or an error; guild repair first; Shift skips the visit; the loot prompts confirmed only for this toon's own click (D004), the sell and mail prompts left asking; summons only out of combat and when teleporting is allowed; Train all within the money; the gossip auto-pick (flight master added by the owner, 1fd9019) makes no pick when two kinds qualify.
**Fix before closing:** none. Verification: python tests/run.py 1340/1340, lint 0 at a3ddbbc; owner check 05.3 passed 2026-12-08.
**Record:** no pre-mortem for this subject; nothing new to record.
**Risk:** the loot confirmation pairs a prompt with the game's own loot window and roll buttons (LootFrame fields, GroupLootFrame clicks); a client change there makes the prompts ask again (safe side), not confirm the wrong one.
**Verdict:** CLOSE

## Progress log
One line per slice: date, slice number (per subject, from 1), box IDs, what shipped, how verified, checkpoint commit/push.
- 2026-12-07, 1, 05.0: owner answer recorded (loot and rolls only); D004 updated. Docs only.
- 2026-12-08, 2, 05.1 and the summon and train-all parts of 05.2: Vendor.lua (module "vendor", off by default; Settings > Vendor & trainer): grey items with a price sold one per 0.2 s (keep list of item IDs, stops on MERCHANT_CLOSED or UI_ERROR_MESSAGE), repair guild first (CanGuildBankRepair, withdraw limit and bank money) else own money, Shift at MERCHANT_SHOW skips both, chat summary; CONFIRM_SUMMON accepted out of combat and when PlayerCanTeleport (AfterCombat, else retried each second while time is left; off by default); Train all button on ClassTrainerFrame buying available services within the money. compliance.md rows. Tests: tests/test_vendor.lua (10). The loot prompts (rest of 05.2) follow in Loot.lua.
- 2026-12-08, 3, 05.2 loot prompts: Loot.lua lootConfirm (off by default): each LootSlot/RollOnLoot call (anyone's) is delimited by a post-hook pairing it with the question it raised; only when the game's loot window (LootFrame.ItemLooted, LootFrame.selectedSlot) or roll button (OnClick post-hooks on GroupLootFrame1-4, same kind) reports its click right after that call, or HaploBox's faster loot pass is the caller, is the question this toon's own; a newer question with Shift held drops a pending answer; a click that raised no question authorises nothing; a slot's question belongs to its loot window (session ends at LOOT_CLOSED); LOOT_BIND_CONFIRM (loot window open) and CONFIRM_LOOT_ROLL (same roll kind) answered a frame later (the events can fire inside the call, before the post-hook) that one question hidden (StaticPopup_Hide with its slot or roll id); Shift skips; sell and mail prompts untouched (05.0). compliance.md row, README loot bullet. Tests: 9 in tests/test_loot.lua with the question raised inside the call (other addons' calls, quiet clicks, same-frame reverse order, roll kind, closed window, Shift, switch off, faster loot before LOOT_OPENED). Codex rounds #563-#566.
- 2026-12-08, sweep, Hindsight (sweep box): touched-files cleanup sweep over the subject's files (exported HB.* names and test seams checked repo-wide: every one has a caller, Bindings.xml included; luacheck 0 unused); duplicates found and merged: the trim pattern (7 copies -> HB.Trim in Core) and minutes:seconds (Meters, Flights -> HB.MinSec); code-rules row. Captain Hindsight review waits for the owner check.
- 2026-12-08, owner check, 05.3: owner in game: automation works. Docs only.
- 2026-12-08, close-out, Hindsight: Captain Hindsight review recorded, verdict CLOSE. Docs only.
