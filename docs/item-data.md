# Item data format

The Item data part writes the saved variable `HaploBoxItems` (account-wide: every character of the WoW account shares the file). Each character writes only its own entry. WoW Forever only: other clients number their containers differently, so the part writes nothing there.

```lua
HaploBoxItems = {
  format = 1,
  chars = {
    ["Name-Realm"] = {
      scanned    = { bags = t, bank = t, mail = t, auctions = t, equipped = t, money = t, currencies = t },
      bags       = { [bag] = { [slot] = entry } },
      bank       = { [bag] = { [slot] = entry } },
      equipped   = { [slot] = entry },
      mail       = { items = { entry, ... }, loaded = n, total = n },
      auctions   = { entry, ... },
      money      = copper,
      currencies = { list = { [currencyID] = quantity }, partial = true | nil },
    },
  },
  account = {
    scanned = { accountBank = t },
    bank    = { [bag] = { [slot] = entry } },
  },
}
```

- **Format.** A table whose `format` is not the current one is replaced as a whole and rebuilt from the game; there is no reader for older formats.
- **Key.** The character's name as the game gives it (a Forever surname included, `"First Last"`), a dash, and `GetNormalizedRealmName()`. Nothing is written until both are known.
- **Entry.** `"itemID"` or `"itemID;count"` when the count is above 1. When the item's link carries more than the id (an enchant, gems, a random suffix or bonus IDs), the item string (`"item:..."`, no colour or name) takes the place of the id: `"item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0"`.
- **Containers.** Bag numbers are the game's `Enum.BagIndex` values: backpack 0, bags 1-4, the reagent bag 5 when the client has it, the keyring -1 only while the game shows it; bank tabs 6-14 (`CharacterBankTab_1..9`). An empty container is an empty table.
- **Bank.** Read only while the bank is open; the last full read stays after it closes.
- **Account bank.** The bank window's shared account bank, tabs 15-23 (`AccountBankTab_1..9`), kept once under `account`, not per character: it belongs to every character that can open it. Read while the bank is open and `C_Bank.CanViewBank(Enum.BankType.Account)` is true, with the same keep-the-last-read rules. Each WoW account's file holds the copy its own characters last saw; when several WoW accounts share one account bank, the newest `scanned.accountBank` is the current one.
- **Mail.** Read only while the mailbox is open, and only when the server's total is readable. `loaded` is how many inbox rows the scan read and `total` how many the server reported. `loaded < total` means part of the inbox was not seen: a reader must never treat an attachment it did not see as gone. Currency attachments are not listed. `loaded = total = 0` is a complete, empty inbox.
- **Auctions.** Only auctions still up (status Active; sold ones are not the character's any more), read only once the game has all owned auctions (`HasFullOwnedAuctionResults`); a full empty answer means none.
- **Currencies.** From the player's currency list. `partial = true` when a collapsed header hid rows (HaploBox never opens the list itself).
- **When.** Bags, equipped items, gold and currencies at login and on their game events; the bank, mail and auctions when their windows show them. A burst of events makes one read 0.2 s later; in combat the read waits until combat ends.
- **Never half a read.** When any slot of a kind cannot be read (an error, a secret value, an item not loaded yet), that kind keeps its previous data and its `scanned` time.
- **Size.** A full character (six 20-slot bags, a 32-slot keyring, nine 98-slot bank tabs with one enchanted item in ten) takes about 21 KB as Lua text.
