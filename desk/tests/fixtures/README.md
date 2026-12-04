# Desk settings fixture

settings.json is the owner's Desk settings file, used by the self-test group `fixtures` to check that Desk reads it with nothing lost.

| Fixture | Source | Written | Build (inferred) |
|---|---|---|---|
| settings.json | C:/Users/<user>/AppData/Local/HaploBox Desk/settings.json | 2026-12-02 20:07 | after 87946c2; the equal 5-man follower slots of fe82609 (20:08), so written by that work in progress or by hand next to settings.json.before-equal-slots |

Redacted, nothing else changed: the five character names in AccountToons became Toon One to Toon Five; MigratedFrom, a local folder, became C:\WoWWindowKit\dist. WtfFolder and TeamAccount were null in the source. Kept: DisplayName ("Notepad++", the title of the window Desk targets in tests), layouts, hotkeys and process names.
