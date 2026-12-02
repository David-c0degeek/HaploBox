using System.Runtime.InteropServices;

namespace HaploBoxDesk;

/// <summary>
/// The move from WoWWindowKit, the name this app had before it joined HaploBox. Desk holds the
/// old app's single-instance name as a lease, so the two never run together in either launch
/// order; it answers old shortcuts without letting them stop it; and on its first start it
/// carries over the old install's settings and, once, the old crash-recovery record.
/// </summary>
internal static class LegacyApp
{
    internal const string MutexName = @"Local\WoWWindowKit.1C825122";
    internal const string ControlWindowName = "WoWWindowKit.Control.1C825122";
    internal const string MarkerName = "window-tracking.restore"; // also the name of Desk's own record (TrayApp)
    internal static readonly string[] ShortcutNames = ["WoWWindowKit.lnk", "WoWWindowKit (old).lnk"];

    // Outcome of the old tracking record, saved in settings so it is never replayed.
    internal const string Pending = "pending", Applied = "applied", Failed = "failed", Discarded = "discarded";

    /// <summary>Takes the old app's single-instance name; null while the old app (or another lease) holds it.</summary>
    internal static Mutex? TakeLease(string name = MutexName)
    {
        var mutex = new Mutex(true, name, out var created);
        if (created) return mutex;
        mutex.Dispose();
        return null;
    }

    /// <summary>What an old WoWWindowKit shortcut may still ask for. Exit is not one of them.</summary>
    internal static bool Allowed(ControlCommand command) =>
        command is ControlCommand.ShowControls or ControlCommand.ShowSettings or ControlCommand.Tray;

    /// <summary>Folders that old WoWWindowKit shortcuts in Start and on the desktop point to.</summary>
    internal static List<string> ShortcutFolders()
    {
        var folders = new List<string>();
        try
        {
            if (Type.GetTypeFromProgID("WScript.Shell") is not { } type) return folders;
            dynamic shell = Activator.CreateInstance(type)!;
            try
            {
                foreach (var place in new[] { Environment.GetFolderPath(Environment.SpecialFolder.Programs), Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory) })
                    foreach (var name in ShortcutNames)
                    {
                        var path = Path.Combine(place, name);
                        if (!File.Exists(path)) continue;
                        string target = shell.CreateShortcut(path).TargetPath;
                        if (Path.GetDirectoryName(target) is { Length: > 0 } folder) folders.Add(folder);
                    }
            }
            finally { Marshal.FinalReleaseComObject(shell); }
        }
        catch (Exception ex) { Program.LogLine($"Could not read old WoWWindowKit shortcuts: {ex.Message}"); }
        return folders;
    }

    /// <summary>The distinct folders, other than Desk's own, that hold settings Desk can load.</summary>
    internal static List<string> ValidInstalls(IEnumerable<string> folders, string ownFolder)
    {
        var own = Path.GetFullPath(ownFolder).TrimEnd(Path.DirectorySeparatorChar);
        var valid = new List<string>();
        foreach (var folder in folders.Select(f => Path.GetFullPath(f).TrimEnd(Path.DirectorySeparatorChar)).Distinct(StringComparer.OrdinalIgnoreCase))
        {
            if (string.Equals(folder, own, StringComparison.OrdinalIgnoreCase)) continue;
            if (IsValidInstall(folder)) valid.Add(folder);
        }
        return valid;
    }

    internal static bool IsValidInstall(string folder)
    {
        try { AppSettings.Load(Path.Combine(folder, "settings.json")); return true; }
        catch (Exception) { return false; }
    }

    /// <summary>
    /// Copies the old install's settings in one atomic save, together with where they came from
    /// and whether an old tracking record waits there. The old files are only read.
    /// </summary>
    internal static AppSettings CarryOver(string oldFolder, string settingsPath)
    {
        var settings = AppSettings.Load(Path.Combine(oldFolder, "settings.json"));
        settings.MigratedFrom = Path.GetFullPath(oldFolder);
        settings.LegacyMarker = File.Exists(Path.Combine(oldFolder, MarkerName)) ? Pending : null;
        settings.Save(settingsPath);
        return settings;
    }

    internal readonly record struct MarkerOutcome(bool BlockTracking, string? Note);

    /// <summary>The owner's answer on first start: an old folder, the defaults, or neither (Desk exits).</summary>
    internal readonly record struct Choice(string? Folder, bool Fresh)
    {
        internal static Choice Cancel => new(null, false);
        internal static Choice StartFresh => new(null, true);
        internal static Choice Use(string folder) => new(folder, false);
    }

    /// <summary>What the first start did: Cancelled means nothing was written and Desk should exit.</summary>
    internal readonly record struct FirstStart(bool Cancelled, bool CarriedOver, string? Note);

    /// <summary>
    /// First start without settings: one valid old install is carried over and named; several or
    /// none ask the owner. Closing the question writes nothing.
    /// </summary>
    internal static FirstStart Begin(IReadOnlyList<string> found, Func<IReadOnlyList<string>, Choice> ask, string settingsPath, string defaultsPath)
    {
        var choice = found.Count == 1 ? Choice.Use(found[0]) : ask(found);
        if (choice.Folder is { } folder)
        {
            CarryOver(folder, settingsPath);
            return new(false, true, $"Using the settings of the old WoWWindowKit in {folder}. Its files were not changed.");
        }
        if (!choice.Fresh) return new(true, false, null);
        AppSettings.Load(defaultsPath).Save(settingsPath);
        return new(false, false, "Started with the default settings. The bundled layouts target a 2560 × 1440 desktop; adjust them in Settings & layout.");
    }

    /// <summary>
    /// Handles the old app's crash-recovery record. It is applied automatically only in the run
    /// that carried the settings over (Desk has no record of its own yet). Any later record that
    /// is still unresolved keeps window tracking off until the owner applies or discards it.
    /// </summary>
    internal static MarkerOutcome HandleMarker(AppSettings settings, string settingsPath, string ownMarker, bool carriedOverThisRun, Action<WindowTracking.Values> apply)
    {
        if (settings.MigratedFrom is not { } folder) return new(false, null);
        var old = Path.Combine(folder, MarkerName);
        if (!File.Exists(old)) return new(false, null);
        if (!Waiting(settings)) return new(false, $"The old WoWWindowKit record {old} was already handled and is kept only as evidence.");
        if (!carriedOverThisRun || settings.LegacyMarker != Pending || File.Exists(ownMarker)) return new(true, Waiting(old));
        if (Use(settings, settingsPath, old, apply) is { } problem) return new(true, problem);
        return new(false, Retire(old, ".migrated")
            ? "Restored Windows' window tracking from the old WoWWindowKit record."
            : $"Restored Windows' window tracking from the old WoWWindowKit record. {old} could not be renamed; it is kept and will not be used again.");
    }

    /// <summary>
    /// True while an old record waits for the owner. A record that was applied or discarded but
    /// could not be renamed is evidence only, recognised by its stamp; any other record at that
    /// path (for example one the old app wrote after a rollback) waits again.
    /// </summary>
    internal static bool Waiting(AppSettings settings)
    {
        if (settings.MigratedFrom is not { } folder) return false;
        var old = Path.Combine(folder, MarkerName);
        if (!File.Exists(old)) return false;
        // An unreadable stamp on either side is unknown, never "already handled".
        return settings.LegacyMarker is not (Applied or Discarded) || settings.LegacyMarkerStamp is not { } handled
            || Stamp(old) is not { } now || now != handled;
    }

    /// <summary>Identifies one record file: its content and last write time.</summary>
    internal static string? Stamp(string path)
    {
        try { return File.ReadAllText(path).Trim() + "@" + File.GetLastWriteTimeUtc(path).Ticks; }
        catch (Exception) { return null; }
    }

    /// <summary>
    /// The owner's choice for a waiting record. Applying it makes the old record the truth, so
    /// Desk's own crash record (from a run that never used tracking) is set aside too and cannot
    /// undo the choice on the next start. Takes effect for window tracking on the next start.
    /// </summary>
    internal static string Resolve(AppSettings settings, string settingsPath, string ownMarker, bool applyRecord, Action<WindowTracking.Values> apply)
    {
        var old = Path.Combine(settings.MigratedFrom!, MarkerName);
        if (applyRecord)
        {
            // Set Desk's competing record aside before any Windows write; if that fails, change nothing.
            if (File.Exists(ownMarker) && !Retire(ownMarker, ".superseded"))
                return $"Nothing was changed: Desk's own record {ownMarker} could not be set aside. Close whatever holds it and choose apply again.";
            if (Use(settings, settingsPath, old, apply) is { } problem) return problem;
            return Retire(old, ".migrated") ? "Restored Windows' window tracking from the old record. Restart Desk to turn tracking back on."
                : $"Restored from the old record; {old} could not be renamed and is kept. Restart Desk to turn tracking back on.";
        }
        Save(settings, settingsPath, Discarded, old);
        return Retire(old, ".discarded") ? "Discarded the old record. Restart Desk to turn tracking back on."
            : $"Discarded the old record; {old} could not be renamed and is kept. Restart Desk to turn tracking back on.";
    }

    private static string Waiting(string old) =>
        $"An old WoWWindowKit window-tracking record waits at {old}. Window tracking stays off until you apply or discard it from the tray menu.";

    /// <summary>Applies the record, then saves that it was used. Null on success, else why not.</summary>
    private static string? Use(AppSettings settings, string settingsPath, string old, Action<WindowTracking.Values> apply)
    {
        string text;
        try { text = File.ReadAllText(old); }
        catch (Exception ex) { return $"Could not read the old WoWWindowKit record {old}: {ex.Message}. Window tracking stays off this run."; }
        if (!WindowTracking.TryParse(text, out var values))
        {
            TrySave(settings, settingsPath, Failed);
            return $"The old WoWWindowKit record {old} is unreadable. Window tracking stays off until you discard it from the tray menu.";
        }
        try { apply(values); }
        catch (Exception ex)
        {
            TrySave(settings, settingsPath, Failed);
            return $"Could not restore Windows' window tracking from {old}: {ex.Message}. Window tracking stays off this run.";
        }
        try { Save(settings, settingsPath, Applied, old); }
        catch (Exception ex) { return $"Restored from {old}, but could not save that it was used ({ex.Message}). Window tracking stays off this run."; }
        return null;
    }

    private static void Save(AppSettings settings, string settingsPath, string state, string? record = null)
    {
        settings.LegacyMarker = state;
        settings.LegacyMarkerStamp = record == null ? null : Stamp(record);
        settings.Save(settingsPath);
    }

    private static void TrySave(AppSettings settings, string settingsPath, string state)
    {
        try { Save(settings, settingsPath, state); } catch (Exception ex) { Program.Log(ex); }
    }

    private static bool Retire(string old, string suffix)
    {
        try { File.Move(old, old + suffix, true); return true; }
        catch (Exception ex) { Program.LogLine($"Could not rename {old}: {ex.Message}"); return false; }
    }
}
