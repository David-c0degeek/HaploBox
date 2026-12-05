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
      class      = "MAGE",   -- the character's class file name
    },
  },
  team = {
    ["Name-Realm"] = { stamp = t, from = "Sender", data = { ...as in chars... } },
  },
  account = {
    scanned = { accountBank = t },
    bank    = { [bag] = { [slot] = entry } },
  },
}
```

- **Format.** A table whose `format` is not the current one is replaced as a whole and rebuilt from the game; there is no reader for older formats.
- **Key.** The character's name as the game gives it (a Forever surname included, `"First Last"`), a dash, and the realm without spaces or hyphens: `GetNormalizedRealmName()` when the game gives it, else `GetRealmName()` (WoW Forever gives only the plain name; `HB.RealmName()`). Nothing is written until both are known.
- **Entry.** `"itemID"` or `"itemID;count"` when the count is above 1. When the item's link carries more than the id (an enchant, gems, a random suffix or bonus IDs), the item string (`"item:..."`, no colour or name) takes the place of the id: `"item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0"`. A reader takes an entry only through `HB.ParseItemEntry`: the id must be a whole number 1..2147483647 and the count 1..1000000; anything else (saved or received) counts nowhere.
- **Containers.** Bag numbers are the game's `Enum.BagIndex` values: backpack 0, bags 1-4, the reagent bag 5 when the client has it, the keyring -1 only while the game shows it, with `GetKeyRingSize()` slots; bank tabs 6-14 (`CharacterBankTab_1..9`). An empty container is an empty table.
- **Bank.** Read only while the bank is open; the last full read stays after it closes.
- **Account bank.** The bank window's shared account bank, tabs 15-23 (`AccountBankTab_1..9`), kept once under `account`, not per character: it belongs to every character that can open it. Read while the bank is open and `C_Bank.CanViewBank(Enum.BankType.Account)` is true, with the same keep-the-last-read rules. Each WoW account's file holds the copy its own characters last saw; when several WoW accounts share one account bank, the newest `scanned.accountBank` is the current one.
- **Mail.** Read only while the mailbox is open, and only when the server's total is readable. `loaded` is how many inbox rows the scan read and `total` how many the server reported. `loaded < total` means part of the inbox was not seen: a reader must never treat an attachment it did not see as gone. Currency attachments are not listed. `loaded = total = 0` is a complete, empty inbox.
- **Auctions.** Only auctions still up (status Active; sold ones are not the character's any more), read only once the game has all owned auctions (`HasFullOwnedAuctionResults`); a full empty answer means none.
- **Currencies.** From the player's currency list. `partial = true` when a collapsed header hid rows (HaploBox never opens the list itself).
- **When.** Bags, equipped items, gold and currencies at login and on their game events; the bank, mail and auctions when their windows show them. A burst of events makes one read 0.2 s later; in combat the read waits until combat ends.
- **Never half a read.** When any slot of a kind cannot be read (an error, a secret value, an item not loaded yet), that kind keeps its previous data and its `scanned` time.
- **Size.** A full character (six 20-slot bags, a 32-slot keyring, nine 98-slot bank tabs with one enchanted item in ten) takes about 21 KB as Lua text.

## The team's characters (ItemSync.lua)

Characters of the other WoW accounts in the team arrive through the "Item data from the team" part and are kept under `team`, newest `stamp` (the record's newest `scanned` time) wins. A key that is one of this account's own characters is never taken from the team: the own account's alts always come from `chars`. `HB.ItemCharacters()` gives both, own first. The account bank is not sent (which WoW accounts share one account bank cannot be known).

HaploBox Desk also fills `team`, on disk, while no WoW client runs: each account gets the other accounts' characters as `{ stamp, from = "Desk", data }`, only for keys that are not its own characters and only when newer than what it holds (desk/README.md, "Item data between accounts").

Messages (addon whispers of kind X, only between accepted team members who are grouped now, checked when each message goes out and when it arrives):

- `X|d|<key>=<stamp>,...`: the sender's own characters; as many messages as needed, each within 255 bytes. Sent at login, on a group change, 10 s after the data changed and every 5 minutes while team members are grouped, at most every 10 s; its messages go one at a time.
- `X|r|<key>`: asks the sender of a newer digest entry for that character. At most two requests wait for an answer at a time, each for 300 s from when it went out; the other newer characters wait their turn (at most 200 remembered).
- `X|c|<id>|<i>|<n>|<piece>`: the answer, up to 128 pieces, one piece queued at a time. A record is kept only as the answer to a request this toon made to that sender.

Record text (`~` between fields, `/` inside a field, `,` between list items):

`v1~k/<key>~t/<stamp>~m/<money>~x/<CLASS>~b/<bag>/<slot>=<entry>,...~n/<bag>/<slot>=<entry>,...~e/<slot>=<entry>,...~a/<entry>,...~l/<loaded>/<total>/<entry>,...~c/<0|1>/<currencyID>=<quantity>,...~s/<kind>=<time>,...`

One `b` or `n` field per bag. A receiver checks every field (entries as above, numbers in range, known kinds) and drops the whole record on anything else.

## Who has what (ItemOwners.lua)

`HB.ItemOwners(id)` counts an item over every character `HB.ItemCharacters()` gives (bags, bank, equipped, mail, auctions) plus the account bank, from an index built when first asked after `ItemDataChanged` or `TeamItemsChanged`. The "Item owners on tooltips" part adds those lines to the item tooltip (GameTooltip and ItemRefTooltip only, not the comparison tooltips; at most ten characters, the hearthstone never). The "Item search" part (`/hb find [text]`, or **Find** on the bag window) lists items whose name holds the text; names not loaded yet are asked for once (C_Item.RequestLoadItemDataByID) and appear when ITEM_DATA_LOAD_RESULT says the game has them; a name that fails to load is left out.
