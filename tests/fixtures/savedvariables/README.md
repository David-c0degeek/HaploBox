# Saved-file fixtures

The owner's HaploBox saved files, as the game wrote them, used by tests/test_saved_fixtures.lua to check that a change loads them with nothing lost. The game's AddOns/HaploBox folder is a junction to this working tree, so each file was written by the tree as it was at that time; the build is given as the range of commits it falls between (inferred from the file time, the tree may have held uncommitted work).

| Fixture | Source (account and realm folders redacted) | Written | Build (inferred) |
|---|---|---|---|
| leader.lua | WTF/Account/<account 1>/SavedVariables/HaploBox.lua | 2026-12-04 11:57 | after 39e52c0, before 5c8416e |
| follower.lua | WTF/Account/<account 3>/SavedVariables/HaploBox.lua | 2026-12-04 11:24 | after c8ae659, before 39e52c0 |
| follower-character.lua | WTF/Account/<account 3>/<realm>/<character>/SavedVariables/HaploBox.lua | 2026-12-04 11:24 | after c8ae659, before 39e52c0 |
| follower-older.lua | WTF/Account/<account 4>/SavedVariables/HaploBox.lua | 2026-12-03 23:21 | after fde9d7d, before 69b8ef0 |

Redacted, nothing else changed: the five character names, as names, lowercase table keys and inside the team message string, became Toon One to Toon Five; the player GUID used as a table key became Player-0000-00000000. Checked and kept: the profile-share text (aura positions, nodeUnknown, styleAccent, teamBuffOverview: settings only), the spell macro names (spell names only), sound paths, icon file IDs and timestamps.
