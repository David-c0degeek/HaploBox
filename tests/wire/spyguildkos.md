# Spy Guild KOS Sync message format

EnemyGuild.lua speaks this format with guild members who run Spy Guild KOS Sync. It was
read from the installed copy (version 2.1.8, SpyGuildKOS/SpyGuildKOS.lua) for its messages
only. That addon states no licence, so none of its code is in HaploBox. `tests/run.py` fails
when the installed copy no longer matches the hash below: read the format again, compare it
with this page and EnemyGuild.lua, then pin the new hash.

sha256: fee774173b2def590a99113317c5d1da0c5314f698c81c60430f8a53f3c7a19c

## Transport

- Addon prefix `SpyGuildKOS`, channel `GUILD` or `WHISPER` (:19, :893-897).
- Each message is one serialized value: `^1`, then the value, then `^^`. Strings are `^S`
  with bytes 0-32, `^`, `~` and 127 escaped as `~` and a letter. Whole numbers are `^N`,
  other numbers `^F<mantissa>^f<exponent>`. Tables are `^T` key value ... `^t`, booleans
  `^B` and `^b`, nil `^Z`. The reader drops control characters and spaces first.
- A message over 255 bytes goes in pieces of 254 bytes plus a mark: `\001` first,
  `\002` middle, `\003` last. A whole message starting with a byte 1-9 gets `\004` first.
- A sender's messages go in order, at its comm library's pace (about one a second after a
  burst).

## Messages

Every message is a table with `op` and `v = 2` (:20). A version other than 2 is ignored.

| op | fields | sent | HaploBox |
|---|---|---|---|
| HELLO | `n` entries, `t` newest change | guild, 20 s after login, every 600 s (:23-24, :1034-1039) | same; reads it (below) |
| PULL | - | whisper, to a member whose HELLO was newer (:1046-1053) | same; answers with LIST |
| LIST | `entries` {name, added, ...}, `tombs` {name, removed}, `rules` guild -> {at, on, by, why}, `exempt` | whisper on PULL, entries in batches of 25, all removals in one message (:900-948) | sends name and added, name and removed, guild -> {at, on} only, all in batches of 25; reads the same fields |
| DELTA | `add` {name, added, ...} or `del` {name, removed} | guild, on a change (:1227-1260, :1285) | same, name and time only |
| GUILDKOS | `guild` and `rule` {at, on}, or `exempt` | guild, on a change (:1215, :1224) | guild rules only |
| PING / PONG | PONG: `n`, `t`, `ver` | whisper | answers PING |
| SCORES, FORGET, REASONS | - | - | ignored |

HELLO: the side with the newer `t` (the same: the larger `n`) holds the newer list. The
other side asks with PULL after a random wait of up to 4 seconds (:1041-1063). That addon
also sends its LIST unasked to an older member; HaploBox waits for the PULL.

## Names and times

- A player's name is "First-Surname" on Forever: the client's surname separator and spaces
  become one hyphen (:98-119). HaploBox keeps the game's form and turns it at the wire.
- Times are Unix seconds (`time()`). The later change wins; at the same second a removal
  wins (:872-891).

## Limits of that addon

- It ignores an add for a player it holds already (:815), and a removal older than its add
  (:881). Changes that arrive out of order can leave its list behind until a member sends it
  a newer change.
- Its HELLO compares only the count and the newest time, so two different lists can look the
  same. HaploBox asks one such member for its list once per session and then sends its own.
- With its "auto apply" off it answers PULL but takes no LIST or change (:1065-1066).
