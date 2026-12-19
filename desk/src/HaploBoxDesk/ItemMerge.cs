using System.Diagnostics;
using System.Globalization;
using System.Text;

namespace HaploBoxDesk;

/// <summary>
/// Copies every account's characters into the other accounts' HaploBox item data, so each toon sees
/// all accounts' items without being grouped. It writes only while no WoW client runs (the game
/// rewrites the whole file at logout), and only the top-level HaploBoxItems value of an account's
/// SavedVariables\HaploBox.lua: every other byte stays. Characters land in HaploBoxItems.team, which
/// the addon already reads; an account's own characters are never written, a team entry is replaced
/// only by a strictly newer one, and the account bank is never copied.
/// The process checks are not a lock: a launcher can start WoW in the moment between the last check
/// and the replace. The displaced file is kept as HaploBox.lua.desk-backup.
/// </summary>
internal static class ItemMerge
{
    internal const string Variable = "HaploBoxItems", BackupName = TeamSource.FileName + ".desk-backup", From = "Desk";
    private const double Format = 1;

    internal sealed record Result(int FilesWritten, int CharactersAdded, bool Stopped);

    /// <summary>
    /// When to merge: at the first look with no client, and 15 seconds after the last client closed; a due
    /// merge waits while the WoW folder is unknown. Switching the setting off and on again looks afresh;
    /// a stopped merge stays stopped until Desk starts again.
    /// </summary>
    internal sealed class Schedule
    {
        internal const long AfterExitMs = 15000;
        private int clientsWere = -1;
        private long due = -1;
        internal bool Stopped;
        internal bool Due(bool enabled, bool clientRunning, bool rootReady, long now)
        {
            if (!enabled || Stopped) { clientsWere = -1; due = -1; return false; }
            if (clientRunning) { clientsWere = 1; due = -1; return false; }
            if (clientsWere != 0) { due = now + (clientsWere == 1 ? AfterExitMs : 0); clientsWere = 0; }
            if (due < 0 || now < due || !rootReady) return false;
            due = -1;
            return true;
        }
    }

    /// <summary>Test seams: a named step of the write ("staged", "before-replace", "replaced"), and the bytes a read-back sees.</summary>
    internal static Action<string>? TestStep;
    internal static Func<byte[], byte[]>? TestReadBack;
    internal static Action<string, string, string?>? TestReplace;

    /// <summary>Is any WoW client running (any process with one of the WoW process names).</summary>
    internal static bool ClientRunning(IEnumerable<string> processNames)
    {
        foreach (var name in processNames)
        {
            var found = Process.GetProcessesByName(name);
            var any = found.Length > 0;
            foreach (var p in found) p.Dispose();
            if (any) return true;
        }
        return false;
    }

    private sealed class Account(string name, string path, byte[] bytes, Dictionary<string, object?> values, (int Start, int End) span, LuaTable items)
    {
        internal readonly string Name = name, Path = path;
        internal readonly byte[] Bytes = bytes;
        internal readonly Dictionary<string, object?> Values = values;
        internal readonly (int Start, int End) Span = span;
        internal readonly LuaTable Items = items;
    }

    internal static Result Run(string accountRoot, Func<bool> clientRunning, Action<string> log)
    {
        if (clientRunning()) { log("item merge: a WoW client is running, nothing written"); return new(0, 0, false); }
        var accounts = new List<Account>();
        foreach (var folder in Directory.EnumerateDirectories(accountRoot).Order(StringComparer.OrdinalIgnoreCase))
        {
            var name = System.IO.Path.GetFileName(folder);
            if (string.Equals(name, "SavedVariables", StringComparison.OrdinalIgnoreCase)) continue;
            var path = System.IO.Path.Combine(folder, "SavedVariables", TeamSource.FileName);
            if (!File.Exists(path)) continue;
            try
            {
                var bytes = SavedVariablesReader.ReadFile(path);
                var (values, spans, lossy) = SavedVariablesReader.ParseWithSpans(bytes);
                if (values.GetValueOrDefault(Variable) is not LuaTable items || items["format"] is not double format || format != Format) continue;
                var span = spans[Variable];
                // A string in the item data that is not valid UTF-8 (raw or through escapes) would be written
                // back changed: such a file is left alone, and nothing is copied from it.
                if (lossy.Any(at => at >= span.Start && at < span.End)) { log($"item merge: {name} skipped (item text that is not UTF-8)"); continue; }
                accounts.Add(new Account(name, path, bytes, values, span, items));
            }
            catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or InvalidDataException)
            {
                log($"item merge: {name} skipped ({(ex is InvalidDataException ? ex.Message : ex.GetType().Name)})");
            }
        }
        var best = Best(accounts);
        int files = 0, added = 0;
        foreach (var account in accounts)
        {
            var count = Fill(account, best);
            if (count == 0) continue;
            var outcome = Write(account, clientRunning, log);
            if (outcome == Outcome.Written) { files++; added += count; log($"item merge: {account.Name} got {count} characters"); }
            if (outcome == Outcome.Stop) return new(files, added, true);
        }
        return new(files, added, false);
    }

    /// <summary>The newest record of every character: own records and team copies; at an equal stamp an own record wins.</summary>
    private static Dictionary<string, (double Stamp, LuaTable Data, bool Own)> Best(List<Account> accounts)
    {
        var best = new Dictionary<string, (double Stamp, LuaTable Data, bool Own)>(StringComparer.Ordinal);
        void Consider(string key, double stamp, LuaTable data, bool own)
        {
            if (stamp <= 0) return;
            if (!best.TryGetValue(key, out var held) || stamp > held.Stamp || (stamp == held.Stamp && own && !held.Own)) best[key] = (stamp, data, own);
        }
        foreach (var account in accounts)
        {
            if (account.Items["chars"] is LuaTable chars)
                foreach (var (key, value) in chars.Entries)
                    if (key is string k && value is LuaTable data) Consider(k, Stamp(data), data, true);
            if (account.Items["team"] is LuaTable team)
                foreach (var (key, value) in team.Entries)
                    if (key is string k && value is LuaTable entry && entry["stamp"] is double s && entry["data"] is LuaTable data) Consider(k, s, data, false);
        }
        return best;
    }

    /// <summary>A record's stamp: its newest scanned time.</summary>
    private static double Stamp(LuaTable data) =>
        data["scanned"] is LuaTable scanned ? scanned.Entries.Values.OfType<double>().DefaultIfEmpty(0).Max() : 0;

    /// <summary>Puts newer characters of the other accounts into this account's team; how many.</summary>
    private static int Fill(Account account, Dictionary<string, (double Stamp, LuaTable Data, bool Own)> best)
    {
        var own = account.Items["chars"] as LuaTable;
        if (account.Items["team"] is not LuaTable team)
        {
            if (account.Items.Entries.ContainsKey("team")) return 0; // something else under team: left alone
            team = new LuaTable();
        }
        var count = 0;
        foreach (var (key, record) in best.OrderBy(b => b.Key, StringComparer.Ordinal))
        {
            if (own != null && own.Entries.ContainsKey(key)) continue;
            var held = team[key] is LuaTable entry && entry["stamp"] is double s ? s : double.NegativeInfinity;
            if (record.Stamp <= held) continue;
            var copy = new LuaTable();
            copy.Entries["stamp"] = record.Stamp;
            copy.Entries["from"] = From;
            copy.Entries["data"] = record.Data;
            team.Entries[key] = copy;
            count++;
        }
        if (count > 0) account.Items.Entries["team"] = team;
        return count;
    }

    private enum Outcome { Written, Skipped, Stop }

    private static Outcome Write(Account account, Func<bool> clientRunning, Action<string> log)
    {
        var text = new StringBuilder();
        Serialize(text, account.Items, 0);
        var middle = Encoding.UTF8.GetBytes(text.ToString());
        var output = new byte[account.Span.Start + middle.Length + (account.Bytes.Length - account.Span.End)];
        account.Bytes.AsSpan(0, account.Span.Start).CopyTo(output);
        middle.CopyTo(output, account.Span.Start);
        account.Bytes.AsSpan(account.Span.End).CopyTo(output.AsSpan(account.Span.Start + middle.Length));
        if (output.Length > SavedVariablesReader.MaxBytes || !Valid(account, output))
        {
            log($"item merge: {account.Name} skipped (the merged file would not read back the same)");
            return Outcome.Skipped;
        }
        var folder = System.IO.Path.GetDirectoryName(account.Path)!;
        var temp = System.IO.Path.Combine(folder, TeamSource.FileName + ".desk-new");
        var backup = System.IO.Path.Combine(folder, BackupName);
        var replacing = false;
        try
        {
            File.WriteAllBytes(temp, output);
            if (!File.ReadAllBytes(temp).AsSpan().SequenceEqual(output)) return Skip(account, temp, log, "the staged file differs");
            TestStep?.Invoke("staged");
            if (!File.ReadAllBytes(account.Path).AsSpan().SequenceEqual(account.Bytes)) return Skip(account, temp, log, "the file changed since it was read");
            if (clientRunning()) return Skip(account, temp, log, "a WoW client started");
            TestStep?.Invoke("before-replace");
            replacing = true;
            (TestReplace ?? File.Replace)(temp, account.Path, backup);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            TryDelete(temp);
            log($"item merge: {account.Name} not written ({ex.GetType().Name})");
            if (File.Exists(account.Path)) return Outcome.Skipped;
            // ReplaceFile can fail after it renamed the live file to the backup name (ERROR_UNABLE_TO_MOVE_REPLACEMENT_2)
            if (replacing) Restore(account, backup, account.Bytes, clientRunning, log);
            else log($"item merge: {account.Name} went missing before it was replaced; nothing is put back");
            return Outcome.Stop;
        }
        TestStep?.Invoke("replaced");
        try
        {
            var displaced = File.ReadAllBytes(backup);
            var live = File.ReadAllBytes(account.Path);
            var seen = TestReadBack?.Invoke(live) ?? live;
            if (displaced.AsSpan().SequenceEqual(account.Bytes) && seen.AsSpan().SequenceEqual(output) && Valid(account, seen)) return Outcome.Written;
            return RollBack(account, output, backup, clientRunning, log);
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            log($"item merge: {account.Name} could not be checked after writing ({ex.GetType().Name}); the old file is {BackupName}");
            return Outcome.Stop;
        }
    }

    private static Outcome Skip(Account account, string temp, Action<string> log, string why)
    {
        TryDelete(temp);
        log($"item merge: {account.Name} not written ({why})");
        return Outcome.Skipped;
    }

    /// <summary>
    /// Puts the displaced file back, atomically, only while no client runs and the live file is still
    /// this merge's output; otherwise the file is left alone and merging stops until Desk starts again.
    /// </summary>
    private static Outcome RollBack(Account account, byte[] output, string backup, Func<bool> clientRunning, Action<string> log)
    {
        var temp = System.IO.Path.Combine(System.IO.Path.GetDirectoryName(account.Path)!, TeamSource.FileName + ".desk-undo");
        byte[]? displaced = null;
        var replacing = false;
        try
        {
            displaced = File.ReadAllBytes(backup);
            File.WriteAllBytes(temp, displaced);
            if (File.ReadAllBytes(temp).AsSpan().SequenceEqual(displaced)
                && File.ReadAllBytes(account.Path).AsSpan().SequenceEqual(output) && !clientRunning())
            {
                replacing = true;
                (TestReplace ?? File.Replace)(temp, account.Path, null);
                log($"item merge: {account.Name} put back as it was (the written file did not check out)");
                return Outcome.Stop;
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            log($"item merge: {account.Name} could not be put back ({ex.GetType().Name})");
            // without a backup name ReplaceFile can fail after it removed the live file (ERROR_UNABLE_TO_MOVE_REPLACEMENT);
            // the live file was this merge's output, and the backup still holds what it displaced
            if (replacing && !File.Exists(account.Path) && Restore(account, backup, displaced!, clientRunning, log))
            {
                TryDelete(temp);
                return Outcome.Stop;
            }
        }
        TryDelete(temp);
        log($"item merge: {account.Name} left as it is; the old file is {BackupName}");
        return Outcome.Stop;
    }

    /// <summary>
    /// After a failed replace left the live file missing: writes back the bytes that replace displaced
    /// (expected), only when the backup still holds exactly those and no client runs. The copy is staged
    /// beside the live file and moved to its name without overwriting, so a failed copy never leaves a
    /// partial live file and a file that appeared meanwhile stays. The backup stays. Returns whether the
    /// live file is back.
    /// </summary>
    private static bool Restore(Account account, string backup, byte[] expected, Func<bool> clientRunning, Action<string> log)
    {
        var staged = System.IO.Path.Combine(System.IO.Path.GetDirectoryName(account.Path)!, TeamSource.FileName + ".desk-restore");
        try
        {
            if (clientRunning())
            {
                log($"item merge: {account.Name} is missing and a WoW client runs; nothing is put back, the old file is {BackupName}");
                return false;
            }
            if (!File.ReadAllBytes(backup).AsSpan().SequenceEqual(expected))
            {
                log($"item merge: {account.Name} is missing and {BackupName} is not the file this merge replaced; nothing is put back");
                return false;
            }
            File.WriteAllBytes(staged, expected);
            if (!File.ReadAllBytes(staged).AsSpan().SequenceEqual(expected))
                log($"item merge: {account.Name} is missing; the copy of {BackupName} did not read back, nothing is put back");
            else if (clientRunning())
                log($"item merge: {account.Name} is missing and a WoW client started; nothing is put back, the old file is {BackupName}");
            else
            {
                File.Move(staged, account.Path);
                log($"item merge: {account.Name} put back from {BackupName}");
                return true;
            }
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            log($"item merge: {account.Name} is missing ({ex.GetType().Name}); the old file is {BackupName}");
        }
        TryDelete(staged);
        return false;
    }

    private static void TryDelete(string path)
    {
        try { File.Delete(path); } catch (Exception ex) when (ex is IOException or UnauthorizedAccessException) { /* left for the next run to overwrite */ }
    }

    /// <summary>The new bytes read back as the original file with only HaploBoxItems changed, to the merged value.</summary>
    private static bool Valid(Account account, byte[] bytes)
    {
        try
        {
            var (values, spans, lossy) = SavedVariablesReader.ParseWithSpans(bytes);
            if (values.Count != account.Values.Count || lossy.Any(at => at >= spans[Variable].Start && at < spans[Variable].End)) return false;
            foreach (var (name, value) in account.Values)
                if (!values.TryGetValue(name, out var now) || !Same(name == Variable ? account.Items : value, now)) return false;
            return true;
        }
        catch (InvalidDataException) { return false; }
    }

    internal static bool Same(object? a, object? b) => (a, b) switch
    {
        (null, null) => true,
        (string x, string y) => string.Equals(x, y, StringComparison.Ordinal),
        (double x, double y) => x.Equals(y),
        (bool x, bool y) => x == y,
        (LuaTable x, LuaTable y) => x.Entries.Count == y.Entries.Count
            && x.Entries.All(e => y.Entries.TryGetValue(e.Key, out var v) && Same(e.Value, v)),
        _ => false,
    };

    /// <summary>Writes a value as WoW-readable Lua data: sorted keys (numbers, then strings), whole numbers without a point.</summary>
    internal static void Serialize(StringBuilder text, object? value, int depth)
    {
        switch (value)
        {
            case null: text.Append("nil"); break;
            case bool b: text.Append(b ? "true" : "false"); break;
            case double d: text.Append(Number(d)); break;
            case string s: Quote(text, s); break;
            case LuaTable table:
                text.Append("{\n");
                var keys = table.Entries.Keys.OrderBy(k => k is string ? 1 : 0).ThenBy(k => k as double? ?? 0).ThenBy(k => k as string, StringComparer.Ordinal);
                foreach (var key in keys)
                {
                    text.Append('\t', depth + 1).Append('[');
                    Serialize(text, key, depth + 1);
                    text.Append("] = ");
                    Serialize(text, table.Entries[key], depth + 1);
                    text.Append(",\n");
                }
                text.Append('\t', depth).Append('}');
                break;
            default: throw new InvalidDataException("not a SavedVariables value");
        }
    }

    private static string Number(double d) =>
        Math.Floor(d) == d && Math.Abs(d) < 9007199254740992 ? ((long)d).ToString(CultureInfo.InvariantCulture) : d.ToString("R", CultureInfo.InvariantCulture);

    private static void Quote(StringBuilder text, string s)
    {
        text.Append('"');
        foreach (var c in s)
        {
            if (c == '"' || c == '\\') text.Append('\\').Append(c);
            else if (c == '\n') text.Append("\\n");
            else if (c < 32 || c == 127) text.Append('\\').Append(((int)c).ToString("D3", CultureInfo.InvariantCulture));
            else text.Append(c);
        }
        text.Append('"');
    }
}
