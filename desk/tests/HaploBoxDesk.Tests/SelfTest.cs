using System.Text;
using System.Diagnostics;
using System.Runtime.InteropServices;

namespace HaploBoxDesk;

/// <summary>
/// In-process integration suite, run by the test exe (<c>HaploBoxDesk.Tests.exe [group,group…]</c>).
/// With no argument it runs every group in order. <c>settings</c>, <c>fixtures</c>, <c>tracking-marker</c>, <c>team</c>, <c>roles</c> and <c>item-merge</c> need no windows. Every
/// other group first builds the shared mock-window fixture (three separate client processes,
/// 5-man layout) and so can also run alone; in a full run later groups inherit the state that
/// earlier ones leave behind (extra clients, the 10-man profile, edited settings), which their
/// checks tolerate. <c>restore</c> always runs last whenever the fixture was built.
/// </summary>
internal static class SelfTest
{
    [StructLayout(LayoutKind.Explicit, Size = 40)]
    private struct TestMouseInput
    {
        [FieldOffset(0)] public uint Type;
        [FieldOffset(8)] public int X;
        [FieldOffset(12)] public int Y;
        [FieldOffset(20)] public uint Flags;
    }
    [DllImport("user32.dll", SetLastError = true)]
    private static extern uint SendInput(uint count, ref TestMouseInput input, int size);
    private const uint MouseEventMove = 1;
    private static readonly List<string> results = [];
    private static readonly List<Process> children = [];
    private static Action? pumpSwaps;

    private static readonly (string Name, Action<Context> Run)[] Groups =
    [
        ("settings", SettingsGroup),
        ("fixtures", FixturesGroup),
        ("tracking-marker", TrackingMarkerGroup),
        ("team", TeamGroup),
        ("roles", RolesGroup),
        ("item-merge", ItemMergeGroup),
        ("swaps", SwapsGroup),
        ("hotkeys", HotkeysGroup),
        ("hover", HoverGroup),
        ("activation", ActivationGroup),
        ("assignment", AssignmentGroup),
        ("controls-ui", ControlsUiGroup),
        ("hooks", HooksGroup),
        ("live-tracking", LiveTrackingGroup),
        ("restart", RestartGroup),
    ];

    private static void Check(bool condition, string name)
    {
        if (!condition) throw new InvalidOperationException("FAIL: " + name);
        results.Add("PASS: " + name);
    }
    private static void Pump(int milliseconds = 80)
    {
        var stop = Environment.TickCount64 + milliseconds;
        while (Environment.TickCount64 < stop) { Application.DoEvents(); pumpSwaps?.Invoke(); Thread.Sleep(10); }
    }
    private static Process StartClient(int number)
    {
        var exe = Environment.ProcessPath!;
        var process = Process.Start(new ProcessStartInfo(exe, $"--test-client {number}") { UseShellExecute = false })!;
        children.Add(process);
        var until = Environment.TickCount64 + 10000;
        do
        {
            process.Refresh();
            if (process.MainWindowHandle != 0) return process;
            Pump(40);
        } while (!process.HasExited && Environment.TickCount64 < until);
        throw new InvalidOperationException($"Test client did not start. Exited={process.HasExited}, exit code={(process.HasExited ? process.ExitCode : 0)}");
    }
    private static void Expose(nint window) => Native.SetWindowPos(window, TestNative.HwndTopMost, 0, 0, 0, 0, Native.NoActivate | Native.SwpNoSize | Native.SwpNoMove);
    private static void Unexpose(nint window) => Native.SetWindowPos(window, TestNative.HwndNoTopMost, 0, 0, 0, 0, Native.NoActivate | Native.SwpNoSize | Native.SwpNoMove);
    private static Keys ToKeys(KeyBinding binding) => (Keys)binding.Key | (binding.Ctrl ? Keys.Control : 0) | (binding.Shift ? Keys.Shift : 0) | (binding.Alt ? Keys.Alt : 0);
    private static void MoveMouseBy(int dx)
    {
        var input = new TestMouseInput { Type = 0, X = dx, Flags = MouseEventMove };
        _ = SendInput(1, ref input, Marshal.SizeOf<TestMouseInput>());   // a nudge only; the checks that follow read the result
    }

    /// <summary>State shared between groups. Window-dependent groups call <see cref="Windows"/> first.</summary>
    private sealed class Context(bool liveApp, string temporary) : IDisposable
    {
        internal readonly bool LiveApp = liveApp;
        internal readonly string Temporary = temporary;
        internal bool HasWindows => manager != null;
        private WindowManager? manager;
        internal WindowManager Manager => manager!;
        internal AppSettings Imported = null!;
        internal HashSet<int> Eligible = [];
        internal Process One = null!, Two = null!, Three = null!;
        internal nint First, OriginalHandle;
        internal nint OriginalStyle;
        internal Native.Placement InitialPlacement;
        internal Rectangle Working;
        internal Native.Point Point;
        internal Func<Native.Point?> RealPointer = null!;
        internal Func<nint, bool> DefaultActivate = null!;

        /// <summary>Builds the mock-window fixture once, then resets the seams each group may have changed.</summary>
        internal WindowManager Windows()
        {
            if (manager == null)
            {
                Imported = AppSettings.Load(Path.Combine(AppContext.BaseDirectory, "settings.default.json"));
                Imported.DisplayName = "A different name";
                // Small real native windows, in separate processes, exercise HWND and foreground boundaries.
                Working = Screen.PrimaryScreen!.WorkingArea;
                foreach (var profile in Imported.Profiles)
                    for (var i = 0; i < profile.Slots.Count; i++)
                    {
                        var slot = profile.Slots[i];
                        slot.X = Working.X + 30 + (i % 5) * 170; slot.Y = Working.Y + 30 + (i / 5) * 170;
                        slot.Width = i == 0 ? 165 : 150; slot.Height = 150;
                    }
                One = StartClient(1); Two = StartClient(2); Three = StartClient(3);
                Eligible = [One.Id, Two.Id, Three.Id];
                manager = new WindowManager(Imported, pid => Eligible.Contains(pid));
                pumpSwaps = manager.Swaps.Process;
                RealPointer = manager.Hover.ReadPointer;
                // Do not steal focus or move the pointer during the user's live session.
                DefaultActivate = LiveApp ? static _ => true : manager.Hover.ActivateWindow;
                manager.Rescan(); Pump();
                Check(manager.Accounts.Count == 3 && manager.Accounts[2].Pid == Two.Id, "Separate-process discovery and existing numbered titles");
                First = manager.Accounts[1].Handle;
                OriginalHandle = manager.Accounts[2].Handle;
                InitialPlacement = manager.Accounts[1].OriginalPlacement;
                OriginalStyle = manager.Accounts[1].OriginalStyle;
                Point = new Native.Point(Imported.Current.Slots[0].X + 20, Imported.Current.Slots[0].Y + 20);
            }
            var m = manager;
            m.Paused = false; m.Editing = false;
            // Live user button state must not make the mock-window assertions nondeterministic.
            m.MouseInputHeld = static () => false;
            m.Hover.ReadPointer = RealPointer;
            m.Hover.ActivateWindow = DefaultActivate;
            m.Hover.SystemTracking = null; m.Hover.RequestActivation = null;
            return m;
        }

        internal void AssertLayout(int main)
        {
            foreach (var pair in Manager.Accounts.Where(p => p.Key <= Manager.Settings.Current.Slots.Count))
            {
                Native.GetWindowRect(pair.Value.Handle, out var actual);
                var slot = pair.Key == main ? 1 : pair.Key == 1 ? main : pair.Key;
                Check(actual.Rectangle == Manager.Settings.Current.Slots[slot - 1].Bounds, $"Main {main}: account {pair.Key} occupies slot {slot}");
            }
        }

        /// <summary>Restores every managed window; safe to call more than once.</summary>
        public void Dispose() { pumpSwaps = null; manager?.Dispose(); }
    }

    internal static int Run(string? filter)
    {
        var report = Path.Combine(AppContext.BaseDirectory, "self-test-results.txt");
        var liveApp = Mutex.TryOpenExisting(Program.InstanceMutexName, out var liveMutex);
        liveMutex?.Dispose();
        var selected = Groups.Select(g => g.Name).ToList();
        if (filter != null)
        {
            var requested = filter.Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries);
            var unknown = requested.Where(name => !selected.Contains(name)).ToArray();
            if (unknown.Length > 0 || requested.Length == 0)
            {
                File.WriteAllLines(report, [$"Unknown self-test group: {string.Join(", ", unknown)}. Groups: {string.Join(", ", selected)}."]);
                return 2;
            }
            selected = selected.Where(requested.Contains).ToList();
        }
        var temporary = Path.Combine(Path.GetTempPath(), "HaploBoxDesk-test-" + Guid.NewGuid().ToString("N"));
        Native.GetCursorPos(out var originalCursor);
        Directory.CreateDirectory(temporary);
        var context = new Context(liveApp, temporary);
        try
        {
            results.Add($"GROUPS: {string.Join(", ", selected)}");
            foreach (var group in Groups.Where(g => selected.Contains(g.Name)))
            {
                results.Add($"GROUP: {group.Name}");
                group.Run(context);
            }
            if (context.HasWindows) RestoreGroup(context);
            results.Add($"SUCCESS: {results.Count(r => r.StartsWith("PASS:", StringComparison.Ordinal))} checks passed; {results.Count(r => r.StartsWith("SKIP:", StringComparison.Ordinal))} test groups skipped.");
            File.WriteAllLines(report, results);
            return 0;
        }
        catch (Exception ex) { results.Add(ex.ToString()); File.WriteAllLines(report, results); return 1; }
        finally
        {
            pumpSwaps = null;
            // Window-free groups never move the pointer, so they leave it alone too.
            if (!liveApp && context.HasWindows) TestNative.SetCursorPos(originalCursor.X, originalCursor.Y);
            context.Dispose();
            foreach (var child in children)
            {
                try { if (!child.HasExited) { child.CloseMainWindow(); if (!child.WaitForExit(1500)) child.Kill(); } } catch { /* best-effort test cleanup */ }
                child.Dispose();
            }
            // Only the explicitly created test scratch folder is removed; keep the results report.
            var resolvedScratch = Path.GetFullPath(temporary);
            var scratchRoot = Path.GetFullPath(Path.Combine(Path.GetTempPath(), "HaploBoxDesk-test-"));
            if (resolvedScratch.StartsWith(scratchRoot, StringComparison.OrdinalIgnoreCase) && resolvedScratch.Length == scratchRoot.Length + 32)
                Directory.Delete(resolvedScratch, true);
        }
    }

    /// <summary>The owner's settings file (desk/tests/fixtures/README.md) is read with nothing lost.</summary>
    private static void FixturesGroup(Context context)
    {
        var source = Path.Combine(AppContext.BaseDirectory, "fixtures", "settings.json");
        if (!File.Exists(source))
        {
            // A published exe has no fixture (desk/test.ps1 makes sure a build has it).
            results.Add("SKIP: The owner's settings file: no fixture next to this exe.");
            return;
        }
        // The file still holds three keys of the removed WoWWindowKit move; they are the only ones dropped.
        var saved = System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(source))!.AsObject();
        string[] removed = ["MigratedFrom", "LegacyMarker", "LegacyMarkerStamp"];
        Check(removed.All(saved.ContainsKey), "The fixture holds the removed keys");
        foreach (var key in removed) saved.Remove(key);
        // Settings added after the fixture was taken load with their defaults.
        Check(!saved.ContainsKey("MergeItemData"), "The fixture predates the item merge setting");
        saved["MergeItemData"] = true;
        var loaded = AppSettings.Load(source);
        Check(System.Text.Json.Nodes.JsonNode.DeepEquals(saved, System.Text.Json.JsonSerializer.SerializeToNode(loaded, AppSettings.JsonOptions)),
            "The owner's settings file is read with every value kept");
        var copy = Path.Combine(context.Temporary, "fixture-settings.json");
        loaded.Save(copy);
        Check(System.Text.Json.Nodes.JsonNode.DeepEquals(saved, System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(copy))),
            "Saving it again writes the same values");
    }

    private static void SettingsGroup(Context context)
    {
        // The product exe carries none of this suite (it lives in the test exe).
        var product = typeof(Program).Assembly;
        Check(product != typeof(SelfTest).Assembly && product.GetType("HaploBoxDesk.SelfTest") == null && product.GetType("HaploBoxDesk.TestClientForm") == null
            && product.GetType("HaploBoxDesk.TestNative") == null, "The Desk exe ships without the self-test and the mock client");
        // First start: the bundled defaults become the settings file; nothing is written when they do not load.
        var defaultsPath = Path.Combine(AppContext.BaseDirectory, "settings.default.json");
        var firstPath = Path.Combine(context.Temporary, "first-start", "settings.json");
        Directory.CreateDirectory(Path.GetDirectoryName(firstPath)!);
        var note = AppSettings.CreateFromDefaults(firstPath, defaultsPath);
        Check(File.Exists(firstPath) && System.Text.Json.Nodes.JsonNode.DeepEquals(System.Text.Json.Nodes.JsonNode.Parse(File.ReadAllText(firstPath)),
            System.Text.Json.JsonSerializer.SerializeToNode(AppSettings.Load(defaultsPath), AppSettings.JsonOptions)) && note.Contains("default settings"),
            "First start copies the bundled defaults and says so");
        var badDefaults = Path.Combine(context.Temporary, "first-start", "bad-defaults.json");
        File.WriteAllText(badDefaults, "{ \"Profiles\": [] }");
        foreach (var defaults in new[] { badDefaults, Path.Combine(context.Temporary, "first-start", "missing.json") })
        {
            var target = Path.Combine(context.Temporary, "first-start", Path.GetFileNameWithoutExtension(defaults) + "-settings.json");
            var threw = false;
            try { AppSettings.CreateFromDefaults(target, defaults); } catch (Exception) { threw = true; }
            Check(threw && !File.Exists(target), $"First start with {Path.GetFileName(defaults)} defaults fails and writes no settings");
        }
        var imported = AppSettings.Load(Path.Combine(AppContext.BaseDirectory, "settings.default.json"));
        Check(imported.Profiles.Count == 2 && imported.Profiles[0].Slots.Count == 5 && imported.Profiles[1].Slots.Count == 10, "Both imported profile sizes");
        Check(imported.DisplayName == "HaploBox-Desk" && AppSettings.DefaultDisplayName == "HaploBox-Desk", "The bundled defaults and a settings file without a name call the app HaploBox-Desk");
        Check(imported.Profiles[0].Slots[0].Bounds == new Rectangle(0, 0, 1880, 1392) && imported.Profiles[1].Slots[9].Bounds == new Rectangle(2048, 1152, 512, 288), "Imported 5-man and 10-man geometry");
        Check(imported.Profiles[1].Slots.Select(s => s.Hotkey).SequenceEqual(Enumerable.Range(1, 10).Select(n => "F" + n)), "10-man F1–F10 bindings");
        var settingsPath = Path.Combine(context.Temporary, "settings.json");
        imported.Save(settingsPath); imported.DisplayName = "A different name"; imported.Save(settingsPath);
        Check(AppSettings.Load(settingsPath).DisplayName == "A different name" && AppSettings.Load(settingsPath + ".bak").DisplayName == AppSettings.DefaultDisplayName, "Custom app name, atomic save and previous-settings backup");
        Check(!File.ReadAllText(settingsPath).Contains("\"Current\"", StringComparison.Ordinal) && !File.ReadAllText(settingsPath).Contains("\"Bounds\"", StringComparison.Ordinal), "Only user-editable settings serialized");
        var invalid = imported.Copy(); invalid.Current.Slots[1].Hotkey = "F1";
        var rejected = false; try { invalid.Validate(); } catch (InvalidDataException) { rejected = true; }
        Check(rejected, "Duplicate hotkeys rejected");
        Check(KeyBinding.Parse("Ctrl+1") == new KeyBinding((int)Keys.D1, true, false, false) && KeyBinding.Parse("NumPad3").Key == (int)Keys.NumPad3
            && KeyBinding.Parse("shift+F13").Shift && KeyBinding.Parse("Alt+Q").ToString() == "Alt+Q" && KeyBinding.Parse("Ctrl+Shift+1").ToString() == "Ctrl+Shift+1", "Broader hotkeys parse and round-trip");
        var unusable = 0;
        foreach (var text in new[] { "1", "Q", "Shift+Q", "Space", "Escape", "Ctrl+LWin", "65", "Ctrl+A, B", "Ctrl+ShiftKey", "Ctrl+" })
            try { KeyBinding.Parse(text); } catch (InvalidDataException) { unusable++; }
        Check(unusable == 10, "Typing, movement, numeric and modifier-only hotkeys rejected");
        invalid = imported.Copy(); invalid.MouseToggleHotkey = "F2";
        rejected = false; try { invalid.Validate(); } catch (InvalidDataException) { rejected = true; }
        Check(rejected, "Mouse-focus toggle cannot reuse a swap key");
        invalid = imported.Copy(); invalid.Current.Slots[0].Height = 0;
        rejected = false; try { invalid.Validate(); } catch (InvalidDataException) { rejected = true; }
        Check(rejected, "Invalid geometry rejected");
        var custom = imported.Copy(); custom.Profiles.Add(new LayoutProfile { Name = "Raid", Slots = imported.Copy().Current.Slots });
        custom.Validate();
        Check(custom.FindProfile("raid") == "Raid" && custom.FindProfile("10-MAN") == "10-man" && custom.FindProfile("nope") == null, "Launcher profile names resolve to any existing profile, case-insensitively");
        Check(LaunchOptions.Parse(["--profile", "Raid", "--tray"]) == new LaunchOptions(ControlCommand.Tray, "Raid")
            && LaunchOptions.Parse(["--controls"]).Command == ControlCommand.ShowControls && LaunchOptions.Parse([]).Command == ControlCommand.ShowControls
            && LaunchOptions.Parse(["--settings", "--tray"]).Command == ControlCommand.ShowSettings && LaunchOptions.Parse(["--exit", "--settings"]).Command == ControlCommand.Exit,
            "Command line maps to one explicit launch command");
        // The receiver acknowledges accepted commands with 1; the sender treats anything else as failure.
        using (var control = new ControlWindow())
        {
            var received = new List<(ControlCommand, string?)>();
            control.Command = (command, profile) => received.Add((command, profile));
            nint Send(int command, string text)
            {
                var buffer = Marshal.StringToHGlobalUni(text);
                try
                {
                    var data = new Native.CopyData { Data = command, Size = text.Length * sizeof(char), Pointer = buffer };
                    return Native.SendMessageTimeout(control.Handle, Native.WmCopyData, 0, ref data, Native.SmtoAbortIfHung, 2000, out var result) != 0 ? result : -1;
                }
                finally { Marshal.FreeHGlobal(buffer); }
            }
            var longName = new string('r', 300);
            Check(Send((int)ControlCommand.Tray, longName) == 1 && Send(99, "Raid") == 0 && Send((int)ControlCommand.Exit, "") == 1
                && received.SequenceEqual([(ControlCommand.Tray, longName), (ControlCommand.Exit, (string?)null)]),
                "IPC accepts long profile names, rejects unknown commands, and reports acceptance to the sender");
        }
    }

    private static void ItemMergeGroup(Context context)
    {
        var root = Path.Combine(context.Temporary, "merge", "Account");
        string FileOf(string account) => Path.Combine(root, account, "SavedVariables", TeamSource.FileName);
        string Items(string own, string team = "") => $$"""
            HaploBoxDB = {
            ["teamW"] = 300,
            ["note"] = "caf\195\169 \"x\"",
            }
            HaploBoxItems = {
            ["format"] = 1,
            ["chars"] = {
            {{own}}
            },
            ["team"] = {
            {{team}}
            },
            ["account"] = {
            ["bank"] = { [15] = { [1] = "2589;23" } },
            },
            }
            HaploBoxTeam = {
            ["leader"] = "Alpha-Realm",
            }
            """;
        static string Char(string key, int stamp, string item) => $$"""["{{key}}"] = { ["scanned"] = { ["bags"] = {{stamp}} }, ["bags"] = { [0] = { [1] = "{{item}}" } }, ["class"] = "MAGE" },""";
        void Save(string account, string text)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(FileOf(account))!);
            File.WriteAllText(FileOf(account), text);
        }
        void Reset()
        {
            if (Directory.Exists(root)) Directory.Delete(root, true);
            Save("ACCOUNT1", Items(Char("Alpha-Realm", 100, "2589;12")));
            Save("ACCOUNT2", Items(Char("Beta-Realm", 200, "6948"), """["Alpha-Realm"] = { ["stamp"] = 50, ["from"] = "Alpha", ["data"] = { ["scanned"] = { ["bags"] = 50 } } },"""));
            Save("ACCOUNT3", Items(Char("Gamma-Realm", 300, "item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0;3"), """["Beta-Realm"] = { ["stamp"] = 999, ["from"] = "Beta", ["data"] = { ["scanned"] = { ["bags"] = 999 } } },"""));
        }
        var lines = new List<string>();
        LuaTable ItemsOf(string account) => (LuaTable)SavedVariablesReader.Parse(SavedVariablesReader.ReadFile(FileOf(account)))["HaploBoxItems"]!;
        LuaTable? TeamEntry(string account, string key) => (ItemsOf(account)["team"] as LuaTable)?[key] as LuaTable;
        bool NoTemp(string account) => !Directory.EnumerateFiles(Path.GetDirectoryName(FileOf(account))!, "*.desk-*").Any(f => !f.EndsWith(ItemMerge.BackupName, StringComparison.Ordinal));
        try
        {
            Reset();
            var before = File.ReadAllBytes(FileOf("ACCOUNT1"));
            var result = ItemMerge.Run(root, () => false, lines.Add);
            Check(result.FilesWritten == 3 && !result.Stopped, $"Item merge writes every account that gains characters ({result.FilesWritten})");
            var a1 = ItemsOf("ACCOUNT1");
            Check(TeamEntry("ACCOUNT1", "Beta-Realm") is { } beta && (double)beta["stamp"]! == 999 && (string)beta["from"]! == ItemMerge.From
                && TeamEntry("ACCOUNT1", "Gamma-Realm") is { } gamma && gamma["data"] is LuaTable gd && gd["bags"] is LuaTable gb
                && gb.Entries[0.0] is LuaTable bag0 && bag0.Entries[1.0] as string == "item:1234:250:0:0:0:0:0:0:20:0:0:0:0:0;3",
                "Item merge copies the other accounts' characters, newest copy winning (a team copy newer than the owner's file counts)");
            Check(TeamEntry("ACCOUNT1", "Alpha-Realm") == null && ((LuaTable)a1["chars"]!)["Alpha-Realm"] is LuaTable,
                "Item merge never writes an account's own character into its team");
            Check(TeamEntry("ACCOUNT3", "Beta-Realm") is { } kept && (string)kept["from"]! == "Beta" && (double)kept["stamp"]! == 999,
                "Item merge keeps a team entry that is as new as the best copy");
            Check(TeamEntry("ACCOUNT2", "Alpha-Realm") is { } a2 && (double)a2["stamp"]! == 100, "Item merge replaces an older team entry");
            Check(ItemMerge.Same(((LuaTable)ItemsOf("ACCOUNT1")["account"]!)["bank"], ((LuaTable)SavedVariablesReader.Parse(before)["HaploBoxItems"]! as LuaTable)!["account"] is LuaTable acc ? acc["bank"] : null)
                && TeamEntry("ACCOUNT1", "Beta-Realm")!["data"] is LuaTable bd && bd["account"] == null,
                "Item merge never copies the account bank");
            var after = File.ReadAllBytes(FileOf("ACCOUNT1"));
            var (_, spansBefore, _) = SavedVariablesReader.ParseWithSpans(before);
            var (_, spansAfter, _) = SavedVariablesReader.ParseWithSpans(after);
            var sb = spansBefore[ItemMerge.Variable]; var sa = spansAfter[ItemMerge.Variable];
            Check(before.AsSpan(0, sb.Start).SequenceEqual(after.AsSpan(0, sa.Start)) && before.AsSpan(sb.End).SequenceEqual(after.AsSpan(sa.End)),
                "Item merge leaves every byte outside HaploBoxItems as it was");
            Check(File.ReadAllBytes(Path.Combine(Path.GetDirectoryName(FileOf("ACCOUNT1"))!, ItemMerge.BackupName)).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "Item merge keeps the displaced file as the backup and leaves no temp file");
            var stamps = Enumerable.Range(1, 3).Select(n => File.GetLastWriteTimeUtc(FileOf("ACCOUNT" + n))).ToList();
            var again = ItemMerge.Run(root, () => false, lines.Add);
            Check(again.FilesWritten == 0 && Enumerable.Range(1, 3).All(n => File.GetLastWriteTimeUtc(FileOf("ACCOUNT" + n)) == stamps[n - 1]), "A second item merge writes nothing");

            Reset();
            before = File.ReadAllBytes(FileOf("ACCOUNT1"));
            Check(ItemMerge.Run(root, () => true, lines.Add).FilesWritten == 0 && File.ReadAllBytes(FileOf("ACCOUNT1")).AsSpan().SequenceEqual(before),
                "Item merge writes nothing while a WoW client runs");
            var calls = 0;
            result = ItemMerge.Run(root, () => ++calls > 1, lines.Add);
            Check(result.FilesWritten == 0 && File.ReadAllBytes(FileOf("ACCOUNT1")).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "A WoW client starting after the file was staged stops the write and leaves no temp file");

            Reset();
            var path1 = FileOf("ACCOUNT1");
            before = File.ReadAllBytes(path1);
            var write = File.GetLastWriteTimeUtc(path1);
            var edited = (byte[])before.Clone();
            var at = Array.IndexOf(edited, (byte)'3');
            edited[at] = (byte)'4'; // teamW 300 -> 400: same length
            ItemMerge.TestStep = step => { if (step == "staged") { File.WriteAllBytes(path1, edited); File.SetLastWriteTimeUtc(path1, write); } };
            ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestStep = null;
            Check(File.ReadAllBytes(path1).AsSpan().SequenceEqual(edited) && NoTemp("ACCOUNT1"),
                "A change that keeps the file's length and write time is seen; nothing is written over it");

            Reset();
            ItemMerge.TestStep = step => { if (step == "before-replace" && File.Exists(path1)) File.WriteAllBytes(path1, edited); };
            result = ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestStep = null;
            Check(result.Stopped && File.ReadAllBytes(path1).AsSpan().SequenceEqual(edited) && NoTemp("ACCOUNT1"),
                "A change in the last moment before the replace is put back exactly, and merging stops");

            Reset();
            before = File.ReadAllBytes(path1);
            ItemMerge.TestReadBack = bytes => [.. bytes.Take(bytes.Length - 2)];
            result = ItemMerge.Run(root, () => false, lines.Add);
            Check(result.Stopped && File.ReadAllBytes(path1).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "A file that does not read back right is put back as it was, and merging stops");
            Reset();
            before = File.ReadAllBytes(path1);
            ItemMerge.TestReadBack = null;
            // ERROR_UNABLE_TO_MOVE_REPLACEMENT_2: the live file renamed to the backup name, the new one not moved in
            ItemMerge.TestReplace = (_, live, backup) => { File.Move(live, backup!, true); throw new IOException("1177"); };
            result = ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestReplace = null;
            Check(result.Stopped && File.ReadAllBytes(path1).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "A replace that fails after moving the live file away puts it back, and merging stops");

            Reset();
            before = File.ReadAllBytes(path1);
            var replaces = 0;
            ItemMerge.TestReadBack = bytes => [.. bytes.Take(bytes.Length - 2)];
            // the undo's replace has no backup name: ERROR_UNABLE_TO_MOVE_REPLACEMENT leaves no live file
            ItemMerge.TestReplace = (from, live, backup) => { if (++replaces == 1) { File.Replace(from, live, backup); return; } File.Delete(live); throw new IOException("1176"); };
            result = ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestReplace = null;
            Check(result.Stopped && File.ReadAllBytes(path1).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "An undo whose replace fails after removing the live file puts the old file back, and merging stops");
            Check(!lines.Skip(lines.Count - 3).Any(l => l.Contains("left as it is", StringComparison.Ordinal)),
                "An undo put back says so, not that the file was left as it is");

            // A stale backup from an earlier merge is never copied over a live file that went away.
            var stale = Encoding.ASCII.GetBytes("HaploBoxItems = { [\"format\"] = 2, [\"chars\"] = {} }");
            var backupPath = Path.Combine(Path.GetDirectoryName(path1)!, ItemMerge.BackupName);
            Reset();
            ItemMerge.TestReadBack = null;
            File.WriteAllBytes(backupPath, stale);
            ItemMerge.TestStep = step => { if (step == "staged") File.Delete(path1); };
            result = ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestStep = null;
            Check(result.Stopped && !File.Exists(path1) && File.ReadAllBytes(backupPath).AsSpan().SequenceEqual(stale) && NoTemp("ACCOUNT1"),
                "A live file removed before the replace is not brought back from an old backup, and merging stops");

            Reset();
            File.WriteAllBytes(backupPath, stale);
            ItemMerge.TestReplace = (_, live, _) => { File.Delete(live); throw new IOException("1177"); };
            result = ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestReplace = null;
            Check(result.Stopped && !File.Exists(path1) && File.ReadAllBytes(backupPath).AsSpan().SequenceEqual(stale) && NoTemp("ACCOUNT1"),
                "A failed replace whose backup is not the file it displaced puts nothing back, and merging stops");

            Reset();
            before = File.ReadAllBytes(path1);
            var started = false;
            ItemMerge.TestReplace = (_, live, backup) => { File.Move(live, backup!, true); started = true; throw new IOException("1177"); };
            result = ItemMerge.Run(root, () => started, lines.Add);
            ItemMerge.TestReplace = null;
            Check(result.Stopped && !File.Exists(path1) && File.ReadAllBytes(backupPath).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "A failed replace puts nothing back while a WoW client runs; the backup keeps the old file");

            Reset();
            before = File.ReadAllBytes(path1);
            ItemMerge.TestReplace = (_, live, backup) => { File.Move(live, backup!, true); started = true; throw new IOException("1177"); };
            started = false;
            var afterReplace = 0;
            result = ItemMerge.Run(root, () => started && ++afterReplace >= 2, lines.Add);
            ItemMerge.TestReplace = null;
            Check(result.Stopped && !File.Exists(path1) && File.ReadAllBytes(backupPath).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "A client that starts while the recovery copy is staged: nothing is moved in, the copy is removed");

            Reset();
            before = File.ReadAllBytes(path1);
            ItemMerge.TestReadBack = bytes => { File.Delete(path1); return [.. bytes.Take(bytes.Length - 2)]; };
            result = ItemMerge.Run(root, () => false, lines.Add);
            ItemMerge.TestReadBack = null;
            Check(result.Stopped && !File.Exists(path1) && File.ReadAllBytes(backupPath).AsSpan().SequenceEqual(before) && NoTemp("ACCOUNT1"),
                "A live file removed before the undo's replace is not put back, and merging stops");
            ItemMerge.TestReadBack = bytes => [.. bytes.Take(bytes.Length - 2)];

            Reset();
            var running = false;
            ItemMerge.TestStep = step => { if (step == "replaced") running = true; };
            result = ItemMerge.Run(root, () => running, lines.Add);
            ItemMerge.TestStep = null; ItemMerge.TestReadBack = null;
            Check(result.Stopped && !File.ReadAllBytes(path1).AsSpan().SequenceEqual(before) && lines.Any(l => l.Contains("left as it is", StringComparison.Ordinal)),
                "With a client started, a file that does not read back right is left alone and logged");

            Reset();
            Save("ACCOUNT2", "HaploBoxItems = { [\"format\"] = 2, [\"chars\"] = {} }");
            var raw = Encoding.ASCII.GetBytes("HaploBoxItems = { [\"format\"] = 1, [\"chars\"] = { [\"G\"] = { [\"scanned\"] = { [\"bags\"] = 5 }, [\"name\"] = \"x\" } } }");
            raw[Array.LastIndexOf(raw, (byte)'x')] = 0xFF; // a raw byte that is not UTF-8
            File.WriteAllBytes(FileOf("ACCOUNT3"), raw);
            before = File.ReadAllBytes(FileOf("ACCOUNT2"));
            ItemMerge.Run(root, () => false, lines.Add);
            Check(File.ReadAllBytes(FileOf("ACCOUNT2")).AsSpan().SequenceEqual(before) && File.ReadAllBytes(FileOf("ACCOUNT3")).AsSpan().SequenceEqual(raw)
                && TeamEntry("ACCOUNT1", "G") == null,
                "Item merge skips another format and a file whose item strings are not valid UTF-8, and copies nothing from it");

            // Not UTF-8 through a Lua escape (plain ASCII source): skipped as donor and as destination.
            Reset();
            var escaped = Items(Char("Delta-Realm", 400, "\\255"));
            Save("ACCOUNT2", escaped);
            var escapedBytes = File.ReadAllBytes(FileOf("ACCOUNT2"));
            ItemMerge.Run(root, () => false, lines.Add);
            Check(File.ReadAllBytes(FileOf("ACCOUNT2")).AsSpan().SequenceEqual(escapedBytes) && TeamEntry("ACCOUNT1", "Delta-Realm") == null,
                "A string that is not UTF-8 through a Lua escape keeps the file out of the merge, as donor and as destination");

            // When: at the first look, 15 s after the last client closed, and only once the WoW folder is known.
            var schedule = new ItemMerge.Schedule();
            Check(!schedule.Due(true, false, false, 0) && schedule.Due(true, false, true, 5000) && !schedule.Due(true, false, true, 10000),
                "A merge due at the start waits for the WoW folder, then runs once");
            Check(!schedule.Due(true, true, true, 20000) && !schedule.Due(true, false, true, 25000) && !schedule.Due(true, false, true, 25000 + ItemMerge.Schedule.AfterExitMs - 1)
                && schedule.Due(true, false, true, 25000 + ItemMerge.Schedule.AfterExitMs), "A merge runs 15 seconds after the last client closed");
            Check(!schedule.Due(false, false, true, 60000) && schedule.Due(true, false, true, 65000), "Switching item sharing on again looks afresh");
            schedule.Stopped = true;
            Check(!schedule.Due(true, false, true, 70000), "A stopped merge stays stopped");
        }
        finally { ItemMerge.TestStep = null; ItemMerge.TestReadBack = null; ItemMerge.TestReplace = null; }
    }

    private static void TeamGroup(Context context)
    {
        const string saved = """
            HaploBoxDB = {
            ["teamW"] = 300,
            ["scale"] = -1.5e-2,
            ["debug"] = false,
            ["note"] = "say \"hi\"\\ \195\169 done",
            ["empty"] = nil,
            }
            HaploBoxTeam = {
            ["leaderEpoch"] = 1796219217,
            ["order"] = {
            "Haplina Wildheart", -- [1]
            "Haplina Pureheart", -- [2]
            "Haplina Runeheart", -- [3]
            },
            ["leader"] = "Haplina Wildheart",
            ["roles"] = {
            ["Haplina Pureheart"] = "healer",
            ["Haplina Wildheart"] = "tank",
            ["Haplina Runeheart"] = "dps",
            },
            }
            """;
        var parsed = SavedVariablesReader.Parse(saved);
        var db = (LuaTable)parsed["HaploBoxDB"]!;
        Check((double)db["teamW"]! == 300 && (double)db["scale"]! == -0.015 && (bool)db["debug"]! == false && (string)db["note"]! == "say \"hi\"\\ \u00e9 done" && db["empty"] == null,
            "SavedVariables reader reads numbers, booleans, nil and escaped strings as WoW writes them");
        var team = TeamSnapshot.From(parsed)!;
        Check(team.Leader == "Haplina Wildheart" && team.Order.SequenceEqual(["Haplina Wildheart", "Haplina Pureheart", "Haplina Runeheart"]) && team.RoleOf("haplina pureheart") == "healer",
            "The HaploBox team is read: leader, order and roles");
        Check(TeamSnapshot.From(SavedVariablesReader.Parse("HaploBoxDB = {}")) == null, "A file without a team has no team");
        var hostile = new[]
        {
            "X = os.execute(\"calc\")", "X = \"unterminated", "X = { 1, 2", "X = [[long]]", "X = 1 + 2", "X = \"\\999\"", "X = { [{}] = 1 }",
            "X = 1\n--[[ block ]]", "X = function() end", "X = \"a\nb\"", "= 1", "X = 0x10", "X = 1e999",
            "X = " + new string('{', SavedVariablesReader.MaxDepth + 1) + new string('}', SavedVariablesReader.MaxDepth + 1),
            "X = {" + string.Concat(Enumerable.Repeat("1,", SavedVariablesReader.MaxValues)) + "}",
        };
        var refused = hostile.Count(text => { try { SavedVariablesReader.Parse(text); return false; } catch (InvalidDataException) { return true; } });
        Check(refused == hostile.Length, $"The reader runs nothing and refuses code, broken text, deep nesting and too many values ({refused}/{hostile.Length})");

        var root = Path.Combine(context.Temporary, "wtf", "Account");
        string File(string account) => Path.Combine(root, account, "SavedVariables", TeamSource.FileName);
        var stamp = DateTime.UtcNow.AddMinutes(-10);
        void Save(string account, string text, int minute)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(File(account))!);
            System.IO.File.WriteAllText(File(account), text);
            System.IO.File.SetLastWriteTimeUtc(File(account), stamp.AddMinutes(minute));
        }
        const string reordered = """
            HaploBoxTeam = {
            ["roles"] = { ["haplina runeheart"] = "DPS", ["Haplina Wildheart"] = "tank", ["Haplina Pureheart"] = "healer" },
            ["leader"] = "haplina wildheart",
            ["order"] = { "Haplina Wildheart", "haplina pureheart", "Haplina Runeheart" },
            }
            """;
        var stale = saved.Replace("[\"Haplina Pureheart\"] = \"healer\"", "[\"Haplina Pureheart\"] = \"dps\"", StringComparison.Ordinal);
        Save("#1", saved, 1); Save("#3", reordered, 2);
        Directory.CreateDirectory(Path.Combine(root, "#9", "SavedVariables"));
        var logged = new List<string>();
        var source = new TeamSource { Log = logged.Add };
        var view = source.Refresh(root, null);
        Check(view.State == TeamState.Agreed && view.Verified != null && source.AccountNames.SequenceEqual(["#1", "#3"]),
            "Accounts that saved the same team in another field order and letter case agree; an account without HaploBox is not a source");
        var partial = saved.Replace("[\"Haplina Runeheart\"] = \"dps\",", "", StringComparison.Ordinal);
        Save("#5", partial, 3);
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Agreed && view.From == "#5" && view.Verified?.RoleOf("Haplina Runeheart") == "dps",
            "An account that has not learned a role yet agrees, and the team takes the role another account knows");
        Save("#6", "HaploBoxTeam = {\n}", 0);
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Agreed && view.Problems.Count == 0,
            "An account whose saved team is still the empty table HaploBox makes at load has no team and blocks nothing");
        foreach (var broken in new[] { "HaploBoxTeam = { [\"leader\"] = 5, [\"order\"] = \"broken\" }", "HaploBoxTeam = { [\"order\"] = { 5 } }" })
        {
            Save("#7", broken, 0);
            view = source.Refresh(root, null);
            Check(view.State != TeamState.Agreed && view.Verified == null && view.Problems.Any(p => p.StartsWith("#7 unreadable", StringComparison.Ordinal)),
                $"A new account whose team fields have the wrong types blocks a verified team ({broken})");
        }
        Save("#7", "HaploBoxTeam = {\n}", 0);
        Check(source.Refresh(root, null).State == TeamState.Agreed, "Once that account's team is the empty table again, nothing is blocked");
        var tankHealer = saved.Replace("[\"Haplina Pureheart\"] = \"healer\",", "", StringComparison.Ordinal);
        var dpsHealer = stale;
        Save("#5", tankHealer, 9);
        Save("#3", dpsHealer, 2);
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Disputed && view.Verified == null && view.From == "#5" && view.Disputing.SequenceEqual(["#1"]),
            "Two older accounts that give one toon different roles disagree, even when the newest save has no role for it");
        Save("#3", reordered, 2);
        System.IO.File.Delete(File("#5")); Directory.Delete(Path.Combine(root, "#5"), true);
        source = new TeamSource { Log = logged.Add };
        source.Refresh(root, null);
        Save("#4", stale, 3);
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Disputed && view.Verified == null && view.From == "#4" && view.Disputing.SequenceEqual(["#3", "#1"]) && view.Team!.RoleOf("Haplina Pureheart") == "dps",
            "An account with an old team that saved last is only the newest candidate: disputed, never verified");
        view = source.Refresh(root, "#1");
        Check(view.State == TeamState.Chosen && view.Verified?.RoleOf("Haplina Pureheart") == "healer", "The account the owner chose counts while accounts disagree");
        Save("#4", saved, 4);
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Agreed, "A changed file is read again: the accounts agree once the old one saves the new team");
        Save("#3", reordered, 6);
        using (new FileStream(File("#3"), FileMode.Open, FileAccess.Read, FileShare.None))
        {
            view = source.Refresh(root, null);
            var chosenLocked = source.Refresh(root, "#3");
            Check(view.State == TeamState.Unconfirmed && view.Verified == null && chosenLocked.State == TeamState.Unconfirmed && chosenLocked.Verified == null,
                "A changed account file that cannot be read (locked) blocks a verified team, also as the chosen account");
        }
        System.IO.File.WriteAllText(File("#3"), "HaploBoxTeam = { [\"leader\"] = ");
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Unconfirmed && view.Verified == null && view.Team != null && view.Problems.Any(p => p.StartsWith("#3 unreadable", StringComparison.Ordinal) && p.Contains("last good", StringComparison.Ordinal)),
            "A broken file keeps its last good team for display only, and nothing is verified");
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Unconfirmed, "A failed read is never cached as fresh: the same broken file stays unconfirmed");
        System.IO.File.WriteAllText(File("#3"), reordered);
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Agreed, "Once the file is readable again it is retried and the accounts agree");
        System.IO.File.WriteAllText(File("#3"), "HaploBoxDB = { [\"teamW\"] = 300 }");
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Unconfirmed && view.Verified == null && view.Problems.Any(p => p.StartsWith("#3 the team is missing", StringComparison.Ordinal)),
            "A file that held a team and is saved again without it blocks a verified team");
        System.IO.File.WriteAllText(File("#3"), "HaploBoxTeam = { [\"leader\"] = \"Haplina Wildheart\", [\"order\"] = {} }");
        view = source.Refresh(root, null);
        var chosenEmpty = source.Refresh(root, "#3");
        Check(view.Verified == null && chosenEmpty.Verified == null && view.Problems.Any(p => p.Contains("no leader or members", StringComparison.Ordinal)),
            "A team without a leader or members is never a team, also as the chosen account");
        System.IO.File.WriteAllText(File("#3"), reordered);
        Check(source.Refresh(root, null).State == TeamState.Agreed, "Recovered once the file has the team again");
        var moved = root + "-away";
        Directory.Move(root, moved);
        view = source.Refresh(root, null);
        Directory.Move(moved, root);
        Check(view.State == TeamState.None && view.Verified == null && source.Refresh(root, null).State == TeamState.Agreed,
            "While the account folder is unavailable there is no team; it comes back when the folder does");
        System.IO.File.Delete(File("#4"));
        view = source.Refresh(root, null);
        Check(view.State == TeamState.Unconfirmed && view.Verified == null && view.Problems.Any(p => p.StartsWith("#4 HaploBox file missing", StringComparison.Ordinal)),
            "A known account whose file disappears blocks a verified team");
        using (var big = new FileStream(File("#4"), FileMode.Create)) big.SetLength(SavedVariablesReader.MaxBytes + 1);
        view = source.Refresh(root, null);
        Check(view.Verified == null && view.Problems.Any(p => p.Contains("larger than 2 MB", StringComparison.Ordinal)), "A file over 2 MB is refused while reading");
        Check(logged.Count > 0 && logged.All(l => l.StartsWith('#') && !l.Contains(root, StringComparison.OrdinalIgnoreCase) && !l.Contains("Haplina", StringComparison.Ordinal)),
            "Team log lines name only the account folder and a reason");
        // Optional: HAPLOBOX_DESK_WTF=<WoW>\WTF\Account also reads a real install (read-only).
        if (Environment.GetEnvironmentVariable("HAPLOBOX_DESK_WTF") is { Length: > 0 } real)
        {
            var live = new TeamSource().Refresh(real, null);
            results.Add("INFO: " + live.Describe());
            Check(live.Team != null, "The real WoW folder gives a team");
        }
        Check(new TeamSource().Refresh(null, null).Verified == null && new TeamSource().Refresh(Path.Combine(root, "nowhere"), null).State == TeamState.None, "No WoW folder: no team");

        var settings = AppSettings.Load(Path.Combine(AppContext.BaseDirectory, "settings.default.json"));
        settings.AccountToons = new() { [0] = "Haplina Wildheart" };
        Check(Throws(settings.Validate), "An account toon needs an account number of 1 or more");
        settings.AccountToons = new() { [1] = "Haplina Wildheart", [2] = "Haplina Pureheart", [3] = "Someone Else" };
        settings.TeamAccount = "..\\x";
        Check(Throws(settings.Validate), "The chosen team account must be a folder name");
        settings.TeamAccount = null;
        settings.Validate();
        using var manager = new WindowManager(settings, _ => false);
        using var controls = new ControlsForm(manager, a => a(), _ => { }, () => { }, () => { }, () => { }, () => { }) { Team = new TeamView(TeamState.Agreed, team, "#1", [], []) };
        Check(controls.ToonText(1) == "Haplina Wildheart · tank · leader" && controls.ToonText(2) == "Haplina Pureheart · healer"
            && controls.ToonText(3) == "Someone Else · not in the team now" && controls.ToonText(4) == "",
            "Controls show each account's toon with role and leader, and flag a toon no longer in the team");
    }
    private static void RolesGroup(Context context)
    {
        var five = new TeamSnapshot("Haplina Wildheart", ["Haplina Wildheart", "Haplina Pureheart", "Haplina Darkheart", "Haplina Runeheart", "Haplina Nightheart"],
            new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase) { ["Haplina Wildheart"] = "tank", ["Haplina Pureheart"] = "healer", ["Haplina Darkheart"] = "dps" });
        var toons = new Dictionary<int, string> { [1] = "Haplina Wildheart", [2] = "Haplina Pureheart", [3] = "Haplina Darkheart", [4] = "Haplina Runeheart", [5] = "Haplina Nightheart" };
        var (homes, reason) = RolePlan.Compute(five, toons, 5, 4);
        Check(reason == null && homes![1] == 1 && homes[2] == 4 && homes[3] == 2 && homes[4] == 3 && homes[5] == 5,
            "By role: the leader owns the main slot, the healer the chosen slot, the others fill the rest in team order");
        var listOrder = five with { Order = ["Haplina Wildheart", "Haplina Pureheart", "Haplina Runeheart", "Haplina Nightheart", "Haplina Darkheart"] };
        Check(RolePlan.Compute(listOrder, toons, 5, 2).Homes is { } byKeys && Enumerable.Range(1, 5).All(a => byKeys[a] == a),
            "The toons that are not leader or healer keep their account key order, whatever order the team list has");
        Check(RolePlan.Compute(five with { Leader = "Haplina Pureheart" }, toons, 5, 4).Homes is { } leaderHeals && leaderHeals[2] == 1 && leaderHeals[1] == 2 && leaderHeals[4] == 4,
            "A leader who heals stays main; the healer slot goes to the next toon in order");
        string? Why(TeamSnapshot? team, Dictionary<int, string> map, int slots = 5, int healer = 2) => RolePlan.Compute(team, map, slots, healer).Reason;
        Check(Why(null, toons) == "the team is not confirmed"
            && Why(five, new Dictionary<int, string>(toons) { [5] = "Someone Else" })!.Contains("not in the team", StringComparison.Ordinal)
            && Why(five, new Dictionary<int, string>(toons) { [5] = "Haplina Darkheart" })!.Contains("two accounts", StringComparison.Ordinal)
            && Why(five, toons.Where(p => p.Key != 3).ToDictionary())!.Contains("account 3 has no toon", StringComparison.Ordinal)
            && Why(five, toons, slots: 10)!.Contains("10 slots", StringComparison.Ordinal)
            && Why(five, toons, healer: 6)!.Contains("healer slot", StringComparison.Ordinal)
            && Why(five with { Leader = "Nobody" }, toons)!.Contains("leader", StringComparison.Ordinal)
            && Why(five with { Order = [.. five.Order.Take(4), "haplina wildheart"] }, toons)!.Contains("twice", StringComparison.Ordinal),
            "Every unclear team or toon list gives a reason and no plan");

        var settings = AppSettings.Load(Path.Combine(AppContext.BaseDirectory, "settings.default.json"));
        using var manager = new WindowManager(settings, _ => false);
        int[] Slots(int main) => [.. Enumerable.Range(1, 5).Select(a => manager.SlotFor(a, main))];
        Check(Slots(1).SequenceEqual([1, 2, 3, 4, 5]) && Slots(2).SequenceEqual([2, 1, 3, 4, 5]) && Slots(3).SequenceEqual([3, 2, 1, 4, 5]) && manager.HomeMain == 1,
            "By account, as today: after F2 then F3 account 2 is back in slot 2, account 1 is in slot 3 and account 3 is main");
        Check(manager.SetHomes(homes) && manager.HomeMain == 1, "Own slots are used while Desk is idle");
        Check(Slots(1).SequenceEqual([1, 4, 2, 3, 5]) && Slots(3).SequenceEqual([2, 4, 1, 3, 5]) && Slots(4).SequenceEqual([3, 4, 2, 1, 5]) && Slots(2).SequenceEqual([4, 1, 2, 3, 5]),
            "By role: each swap sends every toon back to its own slot, the healer stays in its slot until it goes main, and the leader takes the new main's slot");
        manager.Paused = true;
        var (other, _) = RolePlan.Compute(five, toons, 5, 5);
        Check(!manager.SetHomes(other) && RolePlan.Same(manager.Homes, homes), "While Desk is busy (paused, editing, restarting or swapping) own slots do not change");
        manager.Paused = false;
        Check(manager.SetHomes(other) && manager.Homes![2] == 5 && manager.SetHomes(null) && manager.Homes == null && manager.HomeMain == 1,
            "Once idle the new plan is used; turning placement by role off returns to account slots");
        var noRoles = five with { Roles = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase) { ["Haplina Wildheart"] = "tank" } };
        Check(RolePlan.Compute(noRoles, toons, 5, 4).Homes is { } unknown && Enumerable.Range(1, 5).All(a => unknown[a] == a),
            "A toon without a known role is never taken for the healer; with no known healer the slots follow team order");

        settings.PlaceByRole = true; settings.HealerSlot = 4; settings.AccountToons = toons;
        var planned = RolePlan.For(settings, new TeamView(TeamState.Agreed, five, "#1", [], []));
        manager.SwitchProfile("5-man", planned);
        Check(RolePlan.Same(manager.Homes, planned) && manager.MainAccount == 1, "Switching layout by role sets the layout and its own slots in one step");
        var tenMan = settings.Copy(); tenMan.ActiveProfile = "10-man";
        var refusedSwitch = false;
        try { RolePlan.For(tenMan, new TeamView(TeamState.Agreed, five, "#1", [], [])); } catch (InvalidOperationException ex) { refusedSwitch = ex.Message.Contains("10 slots", StringComparison.Ordinal); }
        Check(refusedSwitch && manager.Settings.ActiveProfile == "5-man" && RolePlan.Same(manager.Homes, planned),
            "A layout the team does not fit is refused by role before anything moves");
        settings.PlaceByRole = false;
        Check(RolePlan.For(settings, TeamView.Nothing) == null, "By account, the plan is account slots and needs no team");
        settings.PlaceByRole = true;
        var why = "";
        try { RolePlan.For(settings, TeamView.Nothing with { Problems = ["no WoW client seen yet"] }); } catch (InvalidOperationException ex) { why = ex.Message; }
        Check(why.Contains("not confirmed (No HaploBox team: no WoW client seen yet)", StringComparison.Ordinal), "A refusal says what Desk sees of the team");
        settings.PlaceByRole = false;
        manager.Swaps.SettlingForTest = true;
        var busySwitch = false; var busyApply = false;
        try { manager.SwitchProfile("5-man", other); } catch (InvalidOperationException ex) { busySwitch = ex.Message.Contains("settling", StringComparison.Ordinal); }
        try { manager.ApplyHomes(null); } catch (InvalidOperationException ex) { busyApply = ex.Message.Contains("settling", StringComparison.Ordinal); }
        var before = manager.Settings;
        var draft = before.Copy(); draft.HealerSlot = 5;
        var busySave = false; var saved = 0;
        try { manager.ApplySettings(draft, other, () => saved++); } catch (InvalidOperationException ex) { busySave = ex.Message.Contains("settling", StringComparison.Ordinal); }
        Check(busySwitch && busyApply && busySave && saved == 0 && ReferenceEquals(manager.Settings, before) && RolePlan.Same(manager.Homes, planned),
            "While a swap is settling, a by-role profile switch or settings save changes and moves nothing");
        manager.Swaps.SettlingForTest = false;
        manager.ApplySettings(draft, other, () => saved++);
        Check(saved == 1 && ReferenceEquals(manager.Settings, draft) && RolePlan.Same(manager.Homes, other), "Once settled the same settings save succeeds");
        manager.FailLayoutForTest = () => throw new InvalidOperationException("test failure");
        var failedSave = false;
        try { manager.ApplySettings(before, planned, () => saved++); } catch (InvalidOperationException) { failedSave = true; }
        manager.FailLayoutForTest = null;
        Check(failedSave && saved == 1 && ReferenceEquals(manager.Settings, draft) && RolePlan.Same(manager.Homes, other), "A save whose layout fails keeps the previous settings and own slots");
        manager.ApplySettings(before, planned, () => { });
        manager.SwitchProfile("5-man", other);
        Check(RolePlan.Same(manager.Homes, other), "Once the swap has settled the same switch succeeds");
        manager.SwitchProfile("5-man", planned);
        manager.FailLayoutForTest = () => throw new InvalidOperationException("test failure");
        var failed = false;
        try { manager.ApplyHomes(other); } catch (InvalidOperationException) { failed = true; }
        var failedSwitch = false;
        try { manager.SwitchProfile("10-man", null); } catch (InvalidOperationException) { failedSwitch = true; }
        Check(failed && failedSwitch && RolePlan.Same(manager.Homes, planned) && manager.Settings.ActiveProfile == "5-man",
            "A layout that fails keeps the previous own slots and layout");
        manager.FailLayoutForTest = null;
        Check(manager.SetHomes(other) && RolePlan.Same(manager.Homes, other), "The retry after a failed layout uses the new own slots");
        manager.SetHomes(null);
        settings.HealerSlot = 1;
        Check(Throws(settings.Validate), "The healer slot must be 2 or more");
    }
    private static bool Throws(Action action)
    {
        try { action(); return false; } catch (InvalidDataException) { return true; }
    }
    private static void TrackingMarkerGroup(Context context)
    {
        var markerPath = Path.Combine(context.Temporary, "tracking.restore");
        var system = new WindowTracking.Values(0, 1, 200);
        var applied = 0;
        var crashed = new WindowTracking(markerPath, () => system, v => { system = v; applied++; });
        Check(crashed.Unavailable == null && File.Exists(markerPath) && applied == 0, "Startup records the original tracking values before any change");
        crashed.Set(true); crashed.Set(true);
        Check(system == new WindowTracking.Values(1, 0, 0) && applied == 1, "Enabling tracking applies instant, no-raise values once");
        crashed.Set(false);
        Check(system == new WindowTracking.Values(0, 1, 200), "Disabling restores the user's original tracking values");
        crashed.Set(true); // simulate a crash: never disposed
        var recovered = new WindowTracking(markerPath, () => system, v => system = v);
        Check(system == new WindowTracking.Values(0, 1, 200) && recovered.Original == system && File.ReadAllText(markerPath) == "0 1 200", "Next start repairs tracking left on by a crash");
        recovered.Set(true); recovered.Dispose();
        Check(system == new WindowTracking.Values(0, 1, 200) && !File.Exists(markerPath) && !recovered.Enabled, "Exit restores tracking and removes the marker");
        Check(!recovered.Set(true) && system == new WindowTracking.Values(0, 1, 200), "Tracking stays off after exit");

        // Fault injection: the recovery marker and every system call are checked.
        var blocked = Path.Combine(context.Temporary, "blocked.restore");
        Directory.CreateDirectory(blocked); // a directory where the marker file should go
        applied = 0;
        using (var unwritable = new WindowTracking(blocked, () => system, v => { system = v; applied++; }))
            Check(unwritable.Unavailable != null && !unwritable.Set(true) && applied == 0 && system == new WindowTracking.Values(0, 1, 200),
                "Unwritable recovery marker keeps Windows tracking off for the run");
        using (var unreadable = new WindowTracking(markerPath, () => throw new System.ComponentModel.Win32Exception(5), v => applied++))
            Check(unreadable.Unavailable != null && !unreadable.Set(true) && applied == 0 && !File.Exists(markerPath), "Unreadable system values keep Windows tracking off");

        File.WriteAllText(markerPath, "0 1 200");
        using (var unrepaired = new WindowTracking(markerPath, () => system, _ => throw new System.ComponentModel.Win32Exception(5)))
            Check(unrepaired.Unavailable != null && !unrepaired.Set(true), "A failed crash repair disables tracking for the run");
        Check(File.ReadAllText(markerPath) == "0 1 200", "A failed crash repair keeps the marker for the next start");
        File.Delete(markerPath);

        var failures = 0;
        var refuseEnable = new WindowTracking(markerPath, () => system, v => { if (v.Tracking == 1) { system = system with { ZOrder = 0 }; throw new System.ComponentModel.Win32Exception(5); } system = v; });
        refuseEnable.Failed = _ => failures++;
        Check(!refuseEnable.Set(true) && failures == 1 && system == new WindowTracking.Values(0, 1, 200) && !refuseEnable.RestorePending,
            "A failed enable is reported once and the partial change is rolled back");
        Check(!refuseEnable.Set(true) && failures == 1, "After a failure the hook stops calling into the system");
        refuseEnable.Dispose();
        Check(!File.Exists(markerPath), "A cleanly rolled-back failure removes the marker on exit");

        var broken = false;
        var stuck = new WindowTracking(markerPath, () => system, v => { if (broken) { system = system with { Tracking = 1 }; throw new System.ComponentModel.Win32Exception(5); } system = v; });
        broken = true;
        Check(!stuck.Set(true) && stuck.RestorePending, "A failed restore is remembered");
        stuck.Dispose();
        Check(File.ReadAllText(markerPath) == "0 1 200", "A failed restore on exit keeps the marker");
        broken = false;
        using (var next = new WindowTracking(markerPath, () => system, v => system = v))
            Check(next.Unavailable == null && system == new WindowTracking.Values(0, 1, 200) && next.Original == system, "The next start repairs what the failed restore left behind");

        File.WriteAllText(markerPath, "garbage");
        using (var malformed = new WindowTracking(markerPath, () => system, v => system = v))
            Check(malformed.Unavailable == null && File.ReadAllText(markerPath) == "0 1 200", "A malformed marker is replaced by this run's originals");
        Check(!File.Exists(markerPath), "Disposing an unused tracker removes its marker");
    }

    private static void SwapsGroup(Context context)
    {
        var manager = context.Windows();
        manager.ResetLayout(); Pump();
        context.AssertLayout(1);
        Check(((long)Native.GetWindowLongPtr(manager.Accounts[1].Handle, Native.GwlStyle) & Native.BorderMask) == 0, "Borderless game window style applied");
        foreach (var main in new[] { 2, 3, 2, 1 }) { manager.Swaps.Request(main); Pump(); context.AssertLayout(main); }
        Check(manager.Accounts[2].Handle == context.OriginalHandle, "F-key account identity survives repeated swaps");
        // These counters live in the separate mock-client processes, not the manager.
        foreach (var client in manager.Accounts.Values) TestNative.SendMessage(client.Handle, TestClientForm.CounterMessage, 2, 0);
        manager.Swaps.Request(2); Pump();
        Check(TestNative.SendMessage(manager.Accounts[3].Handle, TestClientForm.CounterMessage, 0, 0) == 0, "Swap leaves unrelated client's native position untouched");
        Check(manager.Accounts.Values.All(w => TestNative.SendMessage(w.Handle, TestClientForm.CounterMessage, 1, 0) == 0), "Swaps do not rewrite any client's window style");
        foreach (var main in new[] { 3, 1, 2, 3, 2, 1 }) manager.Swaps.Request(main);
        Pump(200); context.AssertLayout(1);
        Check(manager.MainAccount == 1, "Rapid async swaps preserve the final logical layout");
        SwapTests.Run(manager, Check);

        // Incident: WoW re-adds frame bits even at correct bounds. Polling must not
        // rewrite that style and trigger another game-driven resize.
        var settle = Environment.TickCount64 + 2000;
        while (manager.Swaps.LayoutSettling() && Environment.TickCount64 < settle) Pump(20);
        var drifting = manager.Accounts[2].Handle;
        void GameChangesItself(Rectangle bounds)
        {
            var current = (long)Native.GetWindowLongPtr(drifting, Native.GwlStyle);
            Native.SetWindowLongPtr(drifting, Native.GwlStyle, (nint)(current | 0x00050000)); // WS_THICKFRAME | WS_MAXIMIZEBOX
            Native.Position(drifting, bounds);
            Pump();
        }
        void AssertObservationDoesNotWrite(string scenario)
        {
            var before = manager.ReadBounds(drifting);
            var style = Native.GetWindowLongPtr(drifting, Native.GwlStyle);
            var foreground = Native.GetForegroundWindow();
            var zoomed = Native.IsZoomed(drifting);
            TestNative.SendMessage(drifting, TestClientForm.CounterMessage, 2, 0);
            for (var tick = 0; tick < 8; tick++) { manager.Rescan(); manager.ObserveLayout(); Pump(20); }
            Check(manager.ReadBounds(drifting) == before && Native.GetWindowLongPtr(drifting, Native.GwlStyle) == style
                && Native.IsZoomed(drifting) == zoomed && Native.GetForegroundWindow() == foreground
                && TestNative.SendMessage(drifting, TestClientForm.CounterMessage, 0, 0) == 0
                && TestNative.SendMessage(drifting, TestClientForm.CounterMessage, 1, 0) == 0, scenario);
        }
        GameChangesItself(manager.Settings.Current.Slots[1].Bounds);
        AssertObservationDoesNotWrite("Polling leaves game frame bits alone at already-correct slot bounds");
        foreach (var size in new[] { new Rectangle(10, 10, 400, 300), new Rectangle(30, 20, 420, 320), new Rectangle(10, 10, 400, 300) })
        {
            GameChangesItself(size);
            AssertObservationDoesNotWrite("Repeated game-driven drift produces no automatic position, style or focus writes");
        }
        if (!context.LiveApp)
        {
            Native.ShowWindow(drifting, Native.SwShowMaximized); Pump(); // maximized by the game
            AssertObservationDoesNotWrite("Polling leaves a game-maximized window alone");
            Native.ShowWindow(drifting, Native.SwShowNoActivate); Pump();
        }
        manager.ResetLayout(); Pump(); context.AssertLayout(1);
        Check(((long)Native.GetWindowLongPtr(drifting, Native.GwlStyle) & Native.BorderMask) == 0,
            "Explicit Reapply layout still restores borderless slot placement");
        foreach (var main in new[] { 2, 3, 2, 3, 1 }) { manager.Swaps.Request(main); manager.ObserveLayout(); }
        Pump(200); context.AssertLayout(1);
        Check(manager.MainAccount == 1, "Rapid swaps with interleaved observation preserve the final layout");
        Check(!manager.Swaps.Request(5), "Missing account swap does nothing");
        manager.Paused = true; Check(!manager.Swaps.Request(2), "Pause blocks swaps"); manager.Paused = false;
    }

    private static void HotkeysGroup(Context context)
    {
        var manager = context.Windows();
        var originalHandle = context.OriginalHandle;
        var swapCalled = 0; var toggled = 0;
        using var router = new KeyboardHook(manager, n => swapCalled = n, () => toggled++, false);
        Check(!router.HandleKey(new((int)Keys.F2, false, false, false), true, 0), "F-keys pass through outside managed WoW windows");
        Check(!router.HandleKey(new((int)Keys.F2, true, false, false), true, originalHandle), "Removed focus-only Ctrl+F2 passes through");
        Check(router.HandleKey(new((int)Keys.F2, false, false, false), true, originalHandle) && swapCalled == 2, "F2 routes to account 2 inside WoW");
        Check(router.HandleKey(new((int)Keys.F2, false, false, false), false, 0), "Consumed key-up remains consumed after focus changes");
        manager.Editing = true;
        Check(!router.HandleKey(new((int)Keys.F2, false, false, false), true, originalHandle), "Settings editing pauses hotkeys"); manager.Editing = false;
        Check(router.HandleKey(new((int)Keys.F, true, true, false), true, originalHandle) && toggled == 1, "Mouse-focus toggle shortcut");
        manager.Paused = true;
        Check(!router.HandleKey(new((int)Keys.F3, false, false, false), true, originalHandle), "Pause reaches the hook snapshot immediately"); manager.Paused = false;
        // Key routing runs off the UI thread in production; it must work from the published snapshot alone.
        var routed = false;
        var routeThread = new Thread(() => routed = router.HandleKey(new((int)Keys.F3, false, false, false), true, originalHandle) && swapCalled == 3);
        routeThread.Start(); routeThread.Join();
        Check(routed, "F3 routes from a non-UI hook thread");
        var previous = manager.Settings;
        var customized = manager.Settings.Copy();
        customized.Current.Slots[2].Hotkey = "NumPad3"; customized.Current.Slots[1].Hotkey = "alt+2"; customized.MouseToggleHotkey = "Alt+M";
        customized.Validate(); manager.Settings = customized;
        router.HandleKey(new((int)Keys.F3, false, false, false), false, 0); // release keys held by earlier checks
        router.HandleKey(new((int)Keys.F, true, true, false), false, 0);
        Check(router.HandleKey(new((int)Keys.NumPad3, false, false, false), true, originalHandle) && swapCalled == 3, "Custom numpad swap key routes");
        Check(!router.HandleKey(new((int)Keys.F3, false, false, false), true, originalHandle), "Replaced swap key passes through");
        Check(router.HandleKey(new((int)Keys.D2, false, false, true), true, originalHandle) && swapCalled == 2, "Alt+2 combination swap key routes");
        router.HandleKey(new((int)Keys.D2, false, false, true), false, 0);
        Check(!router.HandleKey(new((int)Keys.D2, false, false, false), true, originalHandle) && !router.HandleKey(new((int)Keys.D2, true, false, false), true, originalHandle), "Plain 2 and Ctrl+2 pass through when only Alt+2 is bound");
        Check(router.HandleKey(new((int)Keys.M, false, false, true), true, originalHandle) && toggled == 2, "Custom mouse-focus toggle key");
        Check(!router.HandleKey(new((int)Keys.F, true, true, false), true, originalHandle), "Old toggle key passes through once changed");
        router.HandleKey(new((int)Keys.M, false, false, true), false, 0);
        Check(!router.HandleKey(new((int)Keys.M, false, false, false), true, originalHandle), "Plain letters always pass through");
        manager.Settings = previous;
    }

    private static void HoverGroup(Context context)
    {
        var manager = context.Windows();
        var liveApp = context.LiveApp;
        var imported = context.Imported;
        var first = context.First;
        var point = context.Point;
        manager.ResetLayout(); Pump();
        var scanTimer = Stopwatch.StartNew();
        for (var i = 0; i < 10; i++) manager.Rescan();
        results.Add($"INFO: Rescan averages {scanTimer.Elapsed.TotalMilliseconds / 10:F2} ms with cached process identity.");
        Check(manager.Accounts.Count >= 3 && manager.Accounts[2].Handle == context.OriginalHandle, "Cached process identity keeps assignments across scans");
        Expose(first); Pump();
        Check(manager.HoverTarget(point) == first, "Exposed managed window qualifies for hover focus");
        var simulatedPointer = point;
        manager.Hover.ReadPointer = () => simulatedPointer;
        {
            // Windows' tracking is gated in the mouse hook; a fake records what the system would get.
            var requested = new List<bool>();
            manager.Hover.SystemTracking = on => { requested.Add(on); return true; };
            manager.Hover.PointerMoved(point);
            manager.Hover.PointerMoved(new Native.Point(point.X + 1, point.Y));
            Check(requested.SequenceEqual([true]), "Windows tracking turns on once over an exposed managed window");
            manager.Hover.PointerMoved(new Native.Point(-30000, -30000));
            Check(requested.SequenceEqual([true, false]), "Windows tracking turns off outside managed windows");
            manager.Paused = true; manager.Hover.PointerMoved(point); manager.Paused = false;
            manager.Editing = true; manager.Hover.PointerMoved(point); manager.Editing = false;
            var heldInput = manager.MouseInputHeld; manager.MouseInputHeld = static () => true; manager.Hover.PointerMoved(point); manager.MouseInputHeld = heldInput;
            Check(requested.SequenceEqual([true, false]), "Pause, Settings and held mouse buttons keep Windows tracking off");
            manager.Hover.PointerMoved(point);
            var activations = 0; var activate = manager.Hover.ActivateWindow;
            manager.Hover.ActivateWindow = _ => { activations++; return true; };
            manager.Hover.TrackingGraceMs = 60;
            if (Native.GetForegroundWindow() != first)
            {
                manager.Hover.MouseTick();
                Check(manager.Hover.MouseDecision == "Windows tracking" && activations == 0, "App leaves activation to Windows while its tracking is on");
                Thread.Sleep(80); manager.Hover.MouseTick();
                Check(activations == 1, "App activates directly if Windows' tracking did not within the grace period");
            }
            // Swap under a stationary pointer (activation stubbed): tracking must stay off until real movement.
            requested.Clear();
            manager.Swaps.Request(2); Pump(200);
            // The stubbed activation raises nothing: put the new main on top for the native hit-test.
            var swapped = manager.Accounts[2].Handle;
            Expose(swapped); Pump(20);
            manager.Hover.PointerMoved(point);
            Check(requested.SequenceEqual([false]), "Keyboard swap holds Windows tracking off under a stationary pointer");
            manager.Hover.PointerMoved(point with { X = point.X + 1 });
            Check(requested.SequenceEqual([false, true]), "First real mouse movement after a swap re-enables Windows tracking");
            manager.Swaps.Request(1); manager.Hover.PointerMoved(point with { X = point.X + 2 });
            // Real games resize a frame or more later. Until then the old main is still under the pointer.
            var realBounds = manager.ReadBounds; var stale = true;
            manager.ReadBounds = h => stale ? Rectangle.Empty : realBounds(h);
            Pump(200); requested.Clear();
            manager.Swaps.Request(2);
            var activationsBefore = activations; // the swap's own activation is not hover focus
            manager.Hover.PointerMoved(point with { X = point.X + 7 }); // sensor jitter during the resize
            Check(manager.Swaps.LayoutSettling() && !requested.Contains(true), "Mouse movement while swapped windows resize keeps Windows tracking off");
            manager.Hover.MouseTick();
            Check(manager.Hover.MouseDecision == "Layout settling" && activations == activationsBefore, "App hover focus waits for swapped windows to reach their slots");
            stale = false; Pump(200);
            manager.Hover.PointerMoved(point with { X = point.X + 8 });
            Check(!manager.Swaps.LayoutSettling() && requested.LastOrDefault(), "Hover focus resumes once swapped windows reach their slots");
            stale = true; manager.Swaps.SettleTimeoutMs = 60;
            manager.Swaps.Request(1); Thread.Sleep(80);
            Check(!manager.Swaps.LayoutSettling(), "A game that never applies its resize cannot block hover focus past the timeout");
            manager.ReadBounds = realBounds; manager.Swaps.SettleTimeoutMs = 1000; Pump(200);
            manager.Hover.PointerMoved(point with { X = point.X + 9 });
            manager.Hover.PointerMoved(new Native.Point(-30000, -30000));

            // Tracking that refuses (unavailable or failed) must not leave hover waiting for Windows.
            requested.Clear();
            manager.Hover.SystemTracking = on => { requested.Add(on); return false; };
            manager.Hover.PointerMoved(point with { X = point.X + 10 });
            if (Native.GetForegroundWindow() != first)
            {
                var before = activations;
                simulatedPointer = point with { X = point.X + 10 };
                manager.Hover.MouseTick();
                Check(requested.SequenceEqual([true]) && manager.Hover.MouseDecision.StartsWith("Activating", StringComparison.Ordinal) && activations == before + 1,
                    "Refused Windows tracking leaves hover to the app's own activation without a grace delay");
                simulatedPointer = point;
            }
            manager.Hover.SystemTracking = null; manager.Hover.ActivateWindow = activate; manager.Hover.TrackingGraceMs = 150;
            Unexpose(swapped);
        }
        manager.Swaps.Request(2);
        for (var i = 0; i < 25 && !manager.Swaps.Settled; i++) Pump();
        manager.Hover.MouseTick();
        Check(manager.Hover.MouseDecision == "Stationary after swap", "Stationary pointer does not undo a keyboard swap");
        var movement = Stopwatch.StartNew();
        simulatedPointer.X++; manager.Hover.MouseTick();
        Check(manager.Hover.MouseDecision != "Stationary after swap" && manager.Hover.MouseDecision != "Paused", "First mouse movement resumes hover without a 350 ms delay");
        results.Add($"INFO: First movement handled after {movement.Elapsed.TotalMilliseconds:F2} ms (mock windows).");
        {
            // A client that moves the cursor while the swap's windows move, with no mouse input.
            var moves = new List<Native.Point>(); var moveCursor = manager.Swaps.MoveCursor;
            var traces = new List<string>(); var trace = manager.Swaps.Trace;
            manager.Swaps.MoveCursor = moves.Add;
            manager.Swaps.Trace = traces.Add;
            var jumped = point with { X = point.X - 193 };
            manager.ResetLayout(); Pump(); simulatedPointer = point;
            manager.Swaps.Request(2);
            simulatedPointer = jumped;
            manager.Swaps.Process(); manager.Swaps.Process();
            Check(moves.Count == 2 && moves.All(p => p.X == point.X && p.Y == point.Y), "A cursor a client moves during a swap is put back where it stood");
            Check(traces.Count(t => t.Contains("put back", StringComparison.Ordinal)) == 1, "A cursor put back is logged once per position");
            Pump(200); moves.Clear(); simulatedPointer = point;
            manager.Swaps.Request(1);
            manager.Hover.PointerMoved(point with { X = point.X + 3 });
            simulatedPointer = jumped;
            manager.Swaps.Process();
            Check(moves.Count == 0, "A cursor the user moved during a swap stays where it is");
            Pump(200); simulatedPointer = point;
            manager.Swaps.SettleTimeoutMs = 0;
            manager.Swaps.Request(2);
            simulatedPointer = jumped;
            manager.Swaps.Process();
            Check(moves.Count == 0, "A cursor is not put back once hover focus no longer waits for the swap");
            manager.Swaps.SettleTimeoutMs = 1000; Pump(200);
            manager.Swaps.MoveCursor = moveCursor; manager.Swaps.Trace = trace; simulatedPointer = point;
        }
        manager.ResetLayout(); Pump();
        // The last swap left hover waiting for the pointer to leave this point.
        simulatedPointer = new Native.Point(-30000, -30000); manager.Hover.MouseTick();
        Check(manager.Hover.MouseDecision == "Outside", "Leaving the swap's pointer position ends the stationary hold");
        Unexpose(first);
        using (var blocker = new Form { Text = "Non-game overlap", StartPosition = FormStartPosition.Manual, Bounds = imported.Current.Slots[0].Bounds, TopMost = true, ShowInTaskbar = false })
        {
            blocker.Show(); blocker.Activate();
            Native.SetWindowPos(blocker.Handle, TestNative.HwndTopMost, point.X - 20, point.Y - 20, 165, 150, 0); Pump();
            Check(manager.HoverTarget(point) == 0, "Overlapping non-game window blocks focus even inside WoW rectangle");
            simulatedPointer = point;
            if (!liveApp) TestNative.SetCursorPos(point.X, point.Y);
            Pump(100);
            var foreground = Native.GetForegroundWindow();
            manager.Hover.MouseTick();
            if (!liveApp) Check(Native.GetForegroundWindow() == foreground, "Mouse focus does not steal focus outside WoW");
            else results.Add("SKIP: Foreground assertions while the user's app is running; simulated focus does not interrupt live clients.");
            Native.SetWindowPos(blocker.Handle, TestNative.HwndTopMost, context.Working.Right - 250, context.Working.Bottom - 180, 165, 150, 0);
            Expose(first);
            Pump(400);
            var focusDeadline = Environment.TickCount64 + 1500;
            do { manager.Hover.MouseTick(); Pump(50); } while (!liveApp && Native.GetForegroundWindow() != first && Environment.TickCount64 < focusDeadline);
            Native.GetCursorPos(out var observed);
            if (!liveApp && Native.GetForegroundWindow() != first)
                throw new InvalidOperationException($"Focus resume failed: {manager.Hover.MouseDecision}; expected={first}; hover={manager.HoverTarget(observed)}; {manager.Status}; foreground={Native.Title(Native.GetForegroundWindow())}");
            if (!liveApp) Check(true, "Returning pointer to exposed WoW resumes actual cross-process focus");
            var second = manager.Accounts[2].Handle;
            Expose(second);
            var secondSlot = imported.Current.Slots[1];
            simulatedPointer = new Native.Point(secondSlot.X + 20, secondSlot.Y + 20);
            if (!liveApp) TestNative.SetCursorPos(secondSlot.X + 20, secondSlot.Y + 20);
            Pump();
            focusDeadline = Environment.TickCount64 + 1500;
            do { manager.Hover.MouseTick(); Pump(50); } while (!liveApp && Native.GetForegroundWindow() != second && Environment.TickCount64 < focusDeadline);
            if (!liveApp) Check(Native.GetForegroundWindow() == second, "Mouse hover transfers actual focus between client processes");
            Unexpose(second);
        }
        Unexpose(first);
    }

    private static void ActivationGroup(Context context)
    {
        var manager = context.Windows();
        manager.ResetLayout(); Pump();
        var calls = new List<nint>();
        manager.Hover.ActivateWindow = h => { lock (calls) calls.Add(h); return true; };
        using var release = new ManualResetEventSlim();
        using var busy = new ManualResetEventSlim();
        var worker = new FocusWorker(static () => { }, 1000);
        try
        {
            string? ranOn = null;
            using var ran = new ManualResetEventSlim();
            manager.Hover.RequestActivation = job => worker.Run(() => { ranOn = Thread.CurrentThread.Name; job(); ran.Set(); });
            // The worker is stuck in an activation of a busy game.
            worker.Run(() => { busy.Set(); release.Wait(5000); });
            Check(busy.Wait(2000), "Focus worker accepted a blocking activation");
            var target = manager.Accounts[2].Handle;
            var timer = Stopwatch.StartNew();
            Check(manager.Swaps.Request(2) && timer.ElapsedMilliseconds < 500 && !ran.IsSet,
                $"Keyboard swap returns while the focus worker is blocked in an activation ({timer.ElapsedMilliseconds} ms)");
            release.Set();
            Check(ran.Wait(2000) && ranOn == "Mouse focus" && (calls.Contains(target) || Native.GetForegroundWindow() == target), "The swap's activation runs on the focus worker once it is free");
            Pump(200);

            // An explicit layout (or profile / settings change) while the worker is busy drops the stale request.
            release.Reset(); busy.Reset(); ran.Reset();
            lock (calls) calls.Clear();
            worker.Run(() => { busy.Set(); release.Wait(5000); });
            busy.Wait(2000);
            manager.Swaps.Request(3);
            manager.ResetLayout();
            release.Set();
            Check(ran.Wait(2000) && calls.Count == 0, "Reapply layout while an activation is queued drops the stale swap activation");
            Pump(200);

            // Later requests coalesce: only the latest queued activation runs.
            release.Reset(); busy.Reset(); ran.Reset();
            var order = new List<int>();
            worker.Run(() => { busy.Set(); release.Wait(5000); });
            busy.Wait(2000);
            worker.Run(() => { lock (order) order.Add(1); });
            worker.Run(() => { lock (order) order.Add(2); ran.Set(); });
            release.Set();
            ran.Wait(2000); Thread.Sleep(50);
            Check(order.SequenceEqual([2]), "Queued activations coalesce to the latest request");

            // Queued work is revalidated when it runs.
            lock (calls) calls.Clear();
            var generation = manager.Hover.ActivationGeneration;
            manager.Paused = true; manager.Hover.ActivateQueued(target, generation); manager.Paused = false;
            manager.Editing = true; manager.Hover.ActivateQueued(target, generation); manager.Editing = false;
            using (var stranger = new Form { Text = "Not a client", ShowInTaskbar = false })
            {
                stranger.Show(); Pump(20);
                manager.Hover.ActivateQueued(stranger.Handle, generation);
            }
            Check(calls.Count == 0, "A queued activation is dropped after pause, Settings, or for an unmanaged window");
            // Every swap cancellation drops activations queued before it.
            var generations = new List<long> { manager.Hover.ActivationGeneration };
            manager.ResetLayout(); generations.Add(manager.Hover.ActivationGeneration);
            manager.Settings = manager.Settings; generations.Add(manager.Hover.ActivationGeneration);
            manager.SwitchProfile(manager.Settings.ActiveProfile); generations.Add(manager.Hover.ActivationGeneration);
            Check(generations.Zip(generations.Skip(1)).All(p => p.Second > p.First), "An explicit layout, new settings and a profile switch each drop queued activations");
        }
        finally
        {
            release.Set();
            worker.Dispose();
            manager.Hover.RequestActivation = null;
            manager.Hover.ActivateWindow = context.DefaultActivate;
            manager.ResetLayout(); Pump();
        }
    }

    private static void AssignmentGroup(Context context)
    {
        var manager = context.Windows();
        var eligible = context.Eligible;
        var first = context.First;
        manager.ResetLayout(); Pump();
        context.Two.CloseMainWindow(); context.Two.WaitForExit(5000); Pump(); manager.Rescan();
        Check(!manager.Accounts.ContainsKey(2) && manager.Accounts[3].Pid == context.Three.Id, "Client exit leaves a stable empty account slot");
        var replacement = StartClient(2); eligible.Add(replacement.Id); manager.Rescan();
        Check(manager.Accounts[2].Pid == replacement.Id, "Restarted client reclaims the empty account number");
        var forgottenClient = manager.Accounts[2];
        var beforeForgetPlacement = forgottenClient.OriginalPlacement;
        Check(manager.Forget(2), "Forget releases the chosen account");
        Check(!manager.IsManaged(forgottenClient.Handle) && !manager.Input.SwapKeys.Values.Any(v => v.Handle == forgottenClient.Handle), "Forget removes the window from the hook snapshot immediately");
        Pump();
        var releasedPlacement = new Native.Placement { Length = Marshal.SizeOf<Native.Placement>() };
        Native.GetWindowPlacement(forgottenClient.Handle, ref releasedPlacement);
        Check(Native.GetWindowLongPtr(forgottenClient.Handle, Native.GwlStyle) == forgottenClient.OriginalStyle && releasedPlacement.Normal.Rectangle == beforeForgetPlacement.Normal.Rectangle, $"Forget restores original borders and placement (style {Native.GetWindowLongPtr(forgottenClient.Handle, Native.GwlStyle):X}/{forgottenClient.OriginalStyle:X}; show {releasedPlacement.ShowCmd}/{beforeForgetPlacement.ShowCmd}; bounds {releasedPlacement.Normal.Rectangle}/{beforeForgetPlacement.Normal.Rectangle})");
        manager.Rescan(); manager.Rescan();
        Check(!manager.Accounts.ContainsKey(2) && !manager.IsManaged(forgottenClient.Handle) && manager.IsForgotten(forgottenClient), "Repeated rescans never recapture a forgotten window");
        manager.Assign(4, forgottenClient.Handle); Pump();
        Check(manager.Accounts[4].Pid == replacement.Id && !manager.IsForgotten(forgottenClient), "Catch a forgotten window into an explicitly chosen slot");
        Native.GetWindowRect(forgottenClient.Handle, out var caughtBounds);
        Check(caughtBounds.Rectangle == manager.Settings.Current.Slots[3].Bounds, "Caught window occupies the requested physical slot");
        manager.Rescan();
        Check(!manager.Accounts.ContainsKey(2) && manager.Accounts[4].Pid == replacement.Id, "Numbered old title does not override manual slot choice");
        manager.Assign(2, forgottenClient.Handle); Pump();
        Check(manager.Accounts[2].Pid == replacement.Id && !manager.Accounts.ContainsKey(4), "Reassign an existing client into an empty slot");
        var rejectedAssignment = false;
        try { manager.Assign(6, forgottenClient.Handle); } catch (ArgumentOutOfRangeException) { rejectedAssignment = true; }
        Check(rejectedAssignment && manager.Accounts[2].Pid == replacement.Id, "5-man rejects invalid target slots without changing assignments");
        for (var i = 4; i <= 5; i++) eligible.Add(StartClient(i).Id);
        manager.Rescan(); Pump();
        Check(manager.Accounts.Count == 5, "All five clients attached before rapid F2–F5 regression sequence");
        foreach (var client in manager.Accounts.Values) TestNative.SendMessage(client.Handle, TestClientForm.CounterMessage, 2, 0);
        using (var rapidKeys = new KeyboardHook(manager, n => { manager.Swaps.Request(n); manager.ObserveLayout(); }, () => { }, false))
            foreach (var key in new[] { Keys.F2, Keys.F3, Keys.F4, Keys.F5 })
            {
                var binding = new KeyBinding((int)key, false, false, false);
                Check(rapidKeys.HandleKey(binding, true, manager.Accounts[1].Handle), $"Rapid {key} routes with all five clients attached");
                rapidKeys.HandleKey(binding, false, 0);
            }
        Pump(200); context.AssertLayout(5);
        Check(manager.MainAccount == 5 && manager.Accounts.Values.All(w => TestNative.SendMessage(w.Handle, TestClientForm.CounterMessage, 1, 0) == 0),
            "Rapid F2–F5 ends with account 5 main and no frame-style rewrites");
        manager.ResetLayout(); Pump();
        for (var i = 6; i <= 10; i++) eligible.Add(StartClient(i).Id);
        manager.SwitchProfile("10-man"); Pump();
        Check(manager.Accounts.Count == 10, "Switch to 10-man discovers all ten clients");
        var extra = StartClient(11); eligible.Add(extra.Id);
        var originalTen = manager.Accounts[10];
        using (var assignmentMenu = new ContextMenuStrip())
        {
            WindowMenus.AddTo(assignmentMenu, manager, action => action());
            var catcher = (ToolStripMenuItem)assignmentMenu.Items[0];
            Check(catcher.DropDownItems.OfType<ToolStripMenuItem>().Count(item => item.Text?.StartsWith("Slot ", StringComparison.Ordinal) == true) == 10, "Catch menu exposes all ten slots");
            var slotTen = (ToolStripMenuItem)catcher.DropDownItems[9];
            var extraWindow = manager.Discover().Single(w => w.Pid == extra.Id);
            var catchChoice = slotTen.DropDownItems.OfType<ToolStripMenuItem>().Single(item => item.Tag is nint handle && handle == extraWindow.Handle);
            Check(catchChoice.Text == manager.Describe(extraWindow, newest: true).Replace("&", "&&", StringComparison.Ordinal) && catchChoice.Text!.StartsWith("Newest · Unassigned · PID", StringComparison.Ordinal),
                "Tray picker labels the newest unassigned client with the shared description");
            catchChoice.PerformClick(); Pump();
            Check(manager.Accounts[10].Pid == extra.Id && manager.IsForgotten(originalTen), "Tray catch replaces occupied slot 10 and excludes displaced client");
            manager.Forget(10); manager.Rescan();
            Check(!manager.Accounts.ContainsKey(10), "Forgotten replacement and displaced client both stay outside auto-capture");
            var forgetter = (ToolStripMenuItem)assignmentMenu.Items[1];
            forgetter.DropDownItems.OfType<ToolStripMenuItem>().First().PerformClick();
            Check(!manager.Accounts.ContainsKey(1), "Tray forget action releases its numbered account");
            manager.Assign(1, first);
            manager.Assign(10, originalTen.Handle); Pump();
            catchChoice = slotTen.DropDownItems.OfType<ToolStripMenuItem>().Single(item => item.Tag is nint handle && handle == extraWindow.Handle);
            extra.CloseMainWindow(); extra.WaitForExit(5000); Pump();
            var staleRejected = false;
            try { catchChoice.PerformClick(); } catch (InvalidOperationException) { staleRejected = true; }
            Check(staleRejected && manager.Accounts[10].Pid == originalTen.Pid, "Closed tray candidate is rejected without disturbing the current client");
        }
        manager.Swaps.Request(10); Pump(); context.AssertLayout(10);
        manager.ResetLayout(); manager.SaveCurrentPositions();
        Check(manager.Settings.Current.Slots[0].Width == 165, "Save current window positions reads native bounds");
        manager.Assign(2, manager.Accounts[3].Handle); Pump();
        Check(manager.Accounts[2].Pid == context.Three.Id && manager.Accounts[3].Pid == replacement.Id, "Manual account assignment exchanges identities");
        manager.SwitchProfile("5-man"); Pump();
        Check(!manager.IsManaged(manager.Accounts[10].Handle), "5-man excludes extra clients from mouse focus and hotkeys");
        var excluded = manager.Accounts[10];
        Native.GetWindowRect(excluded.Handle, out var released);
        Native.SetWindowPos(excluded.Handle, 0, released.Left + 37, released.Top + 23, 0, 0, Native.NoActivate | Native.NoZOrder | Native.SwpNoSize); Pump();
        Native.GetWindowRect(excluded.Handle, out var byHand);
        manager.ResetLayout(); Pump();
        Native.GetWindowRect(excluded.Handle, out var afterLayout);
        Check(byHand.Rectangle != released.Rectangle && afterLayout.Rectangle == byHand.Rectangle,
            "A client outside the active profile is put back once; a later layout leaves it where it was moved by hand");
        var minimized = StartClient(12);
        Native.ShowWindow(minimized.MainWindowHandle, Native.SwShowMinNoActive); Pump();
        eligible.Add(minimized.Id);
        manager.Assign(5, minimized.MainWindowHandle); Pump();
        TestNative.SendMessage(minimized.MainWindowHandle, TestClientForm.CounterMessage, 2, 0);
        manager.ResetLayout(); Pump();
        Check(!Native.IsIconic(minimized.MainWindowHandle) && ((long)Native.GetWindowLongPtr(minimized.MainWindowHandle, Native.GwlStyle) & Native.WsMinimize) == 0
            && TestNative.SendMessage(minimized.MainWindowHandle, TestClientForm.CounterMessage, 1, 0) == 0,
            "A client minimized when it was found is shown in its slot, and a later layout writes no minimize state into its style");
    }

    /// <summary>Restart this client: close one client, reserve its account, adopt the next new client, touch nothing else.</summary>
    private static void RestartGroup(Context context)
    {
        var manager = context.Windows();
        if (manager.Settings.ActiveProfile != "5-man") { manager.SwitchProfile("5-man"); Pump(); }
        var eligible = context.Eligible;
        manager.Rescan();
        for (var n = 1; n <= 3; n++)
            if (!manager.Accounts.ContainsKey(n)) { eligible.Add(StartClient(n).Id); manager.Rescan(); }
        manager.ResetLayout(); Pump();
        var defaultClose = manager.Restart.CloseClient;
        void ResetCounters() { foreach (var w in manager.Accounts.Values) TestNative.SendMessage(w.Handle, TestClientForm.CounterMessage, 2, 0); }
        bool Untouched(IEnumerable<ManagedWindow> windows) => windows.All(w => TestNative.SendMessage(w.Handle, TestClientForm.CounterMessage, 0, 0) == 0 && TestNative.SendMessage(w.Handle, TestClientForm.CounterMessage, 1, 0) == 0);
        Rectangle Bounds(ManagedWindow w) { Native.GetWindowRect(w.Handle, out var r); return r.Rectangle; }
        bool Refused(Action action) { try { action(); return false; } catch (InvalidOperationException) { return true; } }
        // the closed client may be gone already when the test gets here
        static void WaitForExit(int pid) { try { using var p = Process.GetProcessById(pid); p.WaitForExit(5000); } catch (ArgumentException) { } }

        // Non-main restart; a client started before the restart (titled "WoW 2") must not take account 2.
        var decoy = StartClient(2);
        var old = manager.Accounts[2];
        var others = manager.Accounts.Where(p => p.Key != 2).Select(p => p.Value).ToList();
        ResetCounters();
        Check(Refused(() => manager.Restart.Begin(2, others[0])) && manager.Restart.Account == null && ReferenceEquals(manager.Accounts[2], old),
            "Restart refuses when the slot no longer holds the confirmed client");
        manager.Restart.Begin(2, old);
        Check(manager.Restart.Account == 2 && !manager.Accounts.ContainsKey(2) && !manager.Input.Managed.ContainsKey(old.Handle) && !manager.Swaps.Request(2),
            "Restart detaches only the chosen account and removes it from keys and hover");
        Check(Refused(() => manager.Restart.Begin(3)) && Refused(manager.ResetLayout) && Refused(() => manager.Forget(3)) && Refused(() => manager.SwitchProfile("10-man"))
            && Refused(() => manager.Assign(4, others[0].Handle)) && manager.Settings.ActiveProfile == "5-man" && manager.Restart.Account == 2,
            "A pending restart blocks other restarts, layout, forget, assign and profile changes without side effects");
        WaitForExit(old.Pid); Pump(); manager.Rescan();
        Check(manager.Restart.AwaitingClient && !manager.Accounts.Values.Any(w => w.Pid == old.Pid), "Restart sees the old client exit and waits for a new one");
        Check(Untouched(others), "From close to the old client's exit, no other client gets a position or style change");
        var held = others[0];
        Native.GetWindowRect(held.Handle, out var heldBefore);
        Native.SetWindowPos(held.Handle, 0, heldBefore.Left + 31, heldBefore.Top + 17, 0, 0, Native.NoActivate | Native.NoZOrder | Native.SwpNoSize); Pump();
        var heldMoved = Bounds(held);
        manager.Paused = true; manager.Resume(); Pump();
        Check(!manager.Paused && manager.Restart.Account == 2 && heldMoved != heldBefore.Rectangle && Bounds(held) == heldMoved,
            "Resuming from pause while a restart is pending runs no layout: a client moved by hand stays where it is");
        Native.SetWindowPos(held.Handle, 0, heldBefore.Left, heldBefore.Top, 0, 0, Native.NoActivate | Native.NoZOrder | Native.SwpNoSize); Pump();
        ResetCounters();
        eligible.Add(decoy.Id); manager.Rescan(); Pump();
        Check(!manager.Accounts.ContainsKey(2) && manager.Restart.AwaitingClient, "A client started before the restart never takes the reserved account");
        var decoyAccount = manager.Accounts.FirstOrDefault(p => p.Value.Pid == decoy.Id).Key;
        Check(decoyAccount == 0 || Bounds(manager.Accounts[decoyAccount]) == manager.Settings.Current.Slots[decoyAccount - 1].Bounds, "A client discovered during a restart is placed in its own slot");
        Check(Untouched(others), "From close to other discovery, no other client gets a position or style change");
        Native.SetWindowPos(held.Handle, 0, heldBefore.Left + 31, heldBefore.Top + 17, 0, 0, Native.NoActivate | Native.NoZOrder | Native.SwpNoSize); Pump();
        heldMoved = Bounds(held);
        ResetCounters();
        manager.Paused = true;
        var replacement = StartClient(7); eligible.Add(replacement.Id);
        manager.Resume(); Pump();
        Check(manager.Restart.Account == null && manager.Accounts[2].Pid == replacement.Id && Bounds(manager.Accounts[2]) == manager.Settings.Current.Slots[1].Bounds,
            "The next new client takes the restarted account and its slot, also when it is found as the pause ends");
        Check(Untouched(others) && Bounds(held) == heldMoved,
            "A restart that completes as the pause ends places only the new client: no other client moves or changes style");
        if (decoyAccount != 0) manager.Forget(decoyAccount);
        manager.ResetLayout(); Pump();

        // Restarting the main client keeps the main account and returns the new client to slot 1.
        manager.Swaps.Request(3); Pump(400);
        Check(manager.MainAccount == 3, "Account 3 is main before its restart");
        old = manager.Accounts[3];
        others = manager.Accounts.Values.Where(w => w != old).ToList();
        var otherBounds = others.ToDictionary(w => w.Handle, Bounds);
        ResetCounters();
        manager.Restart.Begin(3);
        WaitForExit(old.Pid); Pump(); manager.Rescan();
        Check(manager.MainAccount == 3 && !manager.Accounts.ContainsKey(3) && manager.Restart.AwaitingClient, "Restarting the main client keeps it the main account");
        replacement = StartClient(8); eligible.Add(replacement.Id); manager.Rescan(); Pump();
        Check(manager.MainAccount == 3 && manager.Accounts[3].Pid == replacement.Id && Bounds(manager.Accounts[3]) == manager.Settings.Current.Slots[0].Bounds,
            "The restarted main client returns to the main slot");
        // Closing the focused client lets Windows activate another one (a Z-order message Desk does
        // not send), so here geometry and style writes are checked rather than every position message.
        Check(others.All(w => Bounds(w) == otherBounds[w.Handle] && TestNative.SendMessage(w.Handle, TestClientForm.CounterMessage, 1, 0) == 0),
            "Restarting the main client moves and restyles no other client");
        manager.ResetLayout(); Pump();

        // A client that ignores the close request: offered once; Keep it restores the exact mapping.
        manager.Restart.CloseClient = static _ => true;
        manager.Restart.ForceAfterMs = 0;
        old = manager.Accounts[2];
        var everyone = manager.Accounts.Values.ToList();
        ResetCounters();
        manager.Restart.Begin(2);
        Check(manager.Restart.ForceEndDue() == old.Pid && manager.Restart.ForceEndDue() == null, "A client that does not close is offered for ending once");
        manager.Restart.Cancel();
        Check(manager.Restart.Account == null && ReferenceEquals(manager.Accounts[2], old) && manager.MainAccount == 1 && manager.Input.Managed.ContainsKey(old.Handle) && Untouched(everyone),
            "Keeping a client that did not close restores its account with no window changes");
        manager.Restart.TimeoutMs = 0;
        manager.Restart.Begin(2); manager.Rescan();
        Check(manager.Restart.Account == null && ReferenceEquals(manager.Accounts[2], old) && manager.Message.Contains("expired", StringComparison.Ordinal) && manager.Message.Contains($"PID {old.Pid}", StringComparison.Ordinal),
            "An expired restart restores a still-running client to its account and says so");
        manager.Restart.TimeoutMs = 10 * 60 * 1000;
        manager.Restart.Begin(2);
        Check(manager.Restart.ForceEndDue() == old.Pid, "Force-end offered for the restart");
        using (var oldProcess = Process.GetProcessById(old.Pid))
        {
            manager.Restart.ForceEnd();
            Check(oldProcess.WaitForExit(5000), "End process ends only the restarting client");
        }
        manager.Rescan();
        Check(manager.Restart.AwaitingClient && manager.Accounts.Values.All(w => w.Valid), "Other clients keep running after a forced end");
        manager.Restart.Cancel(); manager.Rescan();
        Check(manager.Restart.Account == null && !manager.Accounts.ContainsKey(2) && manager.Message.Contains("Catch / assign", StringComparison.Ordinal), "Cancelling after the client exited leaves the slot empty and says what to do");
        Check(Refused(() => manager.Restart.Begin(2)) && manager.Restart.Account == null, "Restart refuses an empty slot without side effects");
        manager.Restart.CloseClient = defaultClose;
        manager.Restart.ForceAfterMs = 20000;
        eligible.Add(StartClient(2).Id); manager.Rescan(); Pump();
        Check(manager.Accounts.ContainsKey(2), "Normal discovery refills the slot after a cancelled restart");

        // Detection: repeated frame-restored drift is reported, and observing writes nothing.
        manager.ResetLayout(); Pump();
        var watched = manager.Accounts[3];
        void GameRestoresFrame(int width)
        {
            var style = (long)Native.GetWindowLongPtr(watched.Handle, Native.GwlStyle) | 0x00C00000;
            Native.SetWindowLongPtr(watched.Handle, Native.GwlStyle, (nint)style);
            var slot = manager.Settings.Current.Slots[2].Bounds;
            Native.Position(watched.Handle, new Rectangle(slot.X, slot.Y, width, slot.Height + 20), frameChanged: true);
            Pump();
            ResetCounters();
            manager.ObserveLayout();
        }
        GameRestoresFrame(200);
        Check(!manager.GraphicsResetSuspected(watched) && Untouched(manager.Accounts.Values), "One frame-restored observation is logged but not yet reported");
        ResetCounters(); manager.ObserveLayout();
        Check(manager.GraphicsResetSuspected(watched) && Untouched(manager.Accounts.Values), "Frame-restored drift seen in two samples, even unchanged, is reported as a suspected graphics reset, with no writes");
        manager.ResetLayout(); Pump();

        // Controls: confirmation gates the restart; the same button cancels it.
        manager.Restart.CloseClient = static _ => true;
        var answer = false;
        using (var panel = new ControlsForm(manager, action => action(), _ => { }, () => { }, () => { }, () => { }, () => { }, _ => answer))
        {
            panel.Show(); Pump();
            var rows = (DataGridView)panel.Controls.Find("controlSlots", true).Single();
            var button = (Button)panel.Controls.Find("controlRestart", true).Single();
            Check(rows.Rows[2].Cells["Window"].Value?.ToString()?.Contains("suspected graphics reset", StringComparison.Ordinal) == true, "Controls name the client with a suspected graphics reset");
            rows.CurrentCell = rows.Rows[1].Cells[0];
            button.PerformClick();
            Check(manager.Restart.Account == null, "Declining the confirmation leaves the client alone");
            // The confirmation runs a nested message loop: the slot can change before Yes returns.
            var confirmed = manager.Accounts[2];
            var swappedIn = manager.Accounts[3];
            using (var swapped = new ControlsForm(manager, action => { try { action(); } catch (InvalidOperationException) { } }, _ => { }, () => { }, () => { }, () => { }, () => { },
                _ => { manager.Assign(2, swappedIn.Handle); return true; }))
            {
                swapped.Show(); Pump();
                var swappedRows = (DataGridView)swapped.Controls.Find("controlSlots", true).Single();
                swappedRows.CurrentCell = swappedRows.Rows[1].Cells[0];
                ((Button)swapped.Controls.Find("controlRestart", true).Single()).PerformClick();
            }
            Check(manager.Restart.Account == null && confirmed.Valid && swappedIn.Valid && ReferenceEquals(manager.Accounts[2], swappedIn),
                "A slot changed during confirmation closes neither client");
            manager.Assign(2, confirmed.Handle); Pump();
            rows.CurrentCell = rows.Rows[1].Cells[0];
            answer = true; button.PerformClick();
            Check(manager.Restart.Account == 2 && button.Text == "Cancel restart" && rows.Rows[1].Cells["Window"].Value?.ToString()?.StartsWith("Restarting", StringComparison.Ordinal) == true,
                "Confirmed Restart client starts the restart and shows it");
            button.PerformClick();
            Check(manager.Restart.Account == null && manager.Accounts.ContainsKey(2) && button.Text == "Restart client", "Cancel restart returns the client to its slot");
        }
        manager.Restart.CloseClient = defaultClose;
    }

    private static void ControlsUiGroup(Context context)
    {
        var manager = context.Windows();
        if (manager.Settings.ActiveProfile != "5-man") { manager.SwitchProfile("5-man"); Pump(); }
        ControlsForm? panel = null;
        var exitClicks = 0;
        using (panel = new ControlsForm(manager, action => action(),
            name => { manager.SwitchProfile(name); panel?.RefreshState(); },
            () => { manager.Settings.MouseFocus = !manager.Settings.MouseFocus; panel?.RefreshState(); },
            () => { manager.Paused = !manager.Paused; panel?.RefreshState(); }, () => { }, () => exitClicks++))
        {
            panel.Show(); panel.RefreshWindows(); Pump();
            var rows = (DataGridView)panel.Controls.Find("controlSlots", true).Single();
            Check(rows.Rows.Count == 5 && !manager.Editing, "Compact controls show the live layout without pausing game management");
            rows.CurrentCell = rows.Rows[2].Cells[0];
            var assigned = manager.Accounts[3];
            ((Button)panel.Controls.Find("controlForget", true).Single()).PerformClick();
            Check(!manager.Accounts.ContainsKey(3) && manager.IsForgotten(assigned), "Control window Forget button releases the selected slot");
            var choices = (ComboBox)panel.Controls.Find("controlWindows", true).Single();
            var choice = choices.Items.Cast<object>().Single(c => c.ToString()!.Contains($"PID {assigned.Pid} ·", StringComparison.Ordinal));
            Check(choice.ToString()!.Contains("Forgotten · PID", StringComparison.Ordinal), "Control window lists a forgotten client with the shared description");
            choices.SelectedItem = choice;
            ((Button)panel.Controls.Find("controlCatch", true).Single()).PerformClick();
            Check(manager.Accounts[3].Handle == assigned.Handle, "Control window catches the chosen client back into the selected slot");
            var picker = (ComboBox)panel.Controls.Find("controlProfile", true).Single();
            picker.SelectedItem = "10-man";
            Check(rows.Rows.Count == 10 && manager.Settings.ActiveProfile == "10-man", "Control window profile picker updates the live layout");
            using var snapshot = new Bitmap(panel.Width, panel.Height);
            panel.DrawToBitmap(snapshot, new Rectangle(Point.Empty, panel.Size));
            snapshot.Save(Path.Combine(AppContext.BaseDirectory, "controls-preview.png"));
            var count = manager.Accounts.Count;
            panel.Close();
            Check(!panel.IsDisposed && !panel.Visible && manager.Accounts.Count == count, "Closing compact controls hides them without detaching clients");
            panel.Show(); Pump();
            Check(panel.Visible && !panel.IsDisposed, "Hidden controls can reopen while management keeps running");
            ((Button)panel.Controls.Find("controlExit", true).Single()).PerformClick();
            Check(exitClicks == 1, "Control window Exit button invokes app shutdown");
        }
        if (manager.Settings.ActiveProfile != "5-man") { manager.SwitchProfile("5-man"); Pump(); }
        AppSettings? edited = null;
        var displayName = manager.Settings.DisplayName;
        using (var form = new SettingsForm(manager, settings => { edited = settings; manager.Settings = settings; }))
        {
            form.Show(); Pump();
            Check(form.Text == displayName, "Settings window uses the configured display name");
            var hint = (Label)form.Controls.Find("hint", true).Single();
            Check(hint.ForeColor == DarkTheme.Muted, "Settings hint starts in the theme's muted colour");
            var names = (TextBox)form.Controls.Find("displayName", true).Single();
            names.Text = AppSettings.DefaultDisplayName;
            var profilePicker = (ComboBox)form.Controls.Find("profiles", true).Single();
            profilePicker.SelectedItem = "10-man"; Pump();
            var layout = (DataGridView)form.Controls.Find("layout", true).Single();
            Check(layout.Rows.Count == 10, "Layout editor switches to ten slots");
            // Drive the recorder through the grid's real key path.
            layout.CurrentCell = layout.Rows[0].Cells["Hotkey"];
            var press = typeof(HotkeyGrid).GetMethod("ProcessCmdKey", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)!;
            var keyMessage = new Message();
            var slotOneKey = (string?)layout.Rows[0].Cells["Hotkey"].Value;
            var slotTwoKey = (string?)layout.Rows[1].Cells["Hotkey"].Value;
            Check((bool)press.Invoke(layout, [keyMessage, ToKeys(KeyBinding.Parse(slotTwoKey!))])! && (string?)layout.Rows[0].Cells["Hotkey"].Value == slotTwoKey && (string?)layout.Rows[1].Cells["Hotkey"].Value == slotOneKey,
                "Pressing another slot's key records it and swaps the two keys");
            layout.CurrentCell = layout.Rows[2].Cells["Hotkey"];
            press.Invoke(layout, [keyMessage, Keys.Control | Keys.D3]);
            Check((string?)layout.Rows[2].Cells["Hotkey"].Value == "Ctrl+3", "Ctrl+digit recorded as a swap key");
            layout.CurrentCell = layout.Rows[3].Cells["Hotkey"];
            press.Invoke(layout, [keyMessage, Keys.Alt | Keys.D1]);
            Check((string?)layout.Rows[3].Cells["Hotkey"].Value == "Alt+1", "Alt+1 recorded as a swap key");
            press.Invoke(layout, [keyMessage, Keys.Control | Keys.Shift | Keys.F4]);
            Check((string?)layout.Rows[3].Cells["Hotkey"].Value == "Ctrl+Shift+F4", "Multi-modifier combination recorded");
            Check(hint.ForeColor == DarkTheme.Muted, "Settings hint keeps the muted colour after recording a key");
            press.Invoke(layout, [keyMessage, Keys.Alt | Keys.D1]);
            layout.CurrentCell = layout.Rows[2].Cells["Hotkey"];
            press.Invoke(layout, [keyMessage, Keys.Q]);
            Check((string?)layout.Rows[2].Cells["Hotkey"].Value == "Ctrl+3" && hint.Text.Contains("need Ctrl or Alt", StringComparison.Ordinal) && hint.ForeColor == DarkTheme.Warning, "Plain letter refused with an explanation");
            Check(!(bool)press.Invoke(layout, [keyMessage, Keys.Down])!, "Arrow keys still navigate the grid");
            var toggleBox = (HotkeyBox)form.Controls.Find("toggleKey", true).Single();
            var toggleBefore = toggleBox.Text;
            Check(toggleBox.HotkeyPressed!(KeyBinding.Parse(slotOneKey!)) && toggleBox.Text == toggleBefore, "Toggle key refuses a swap key");
            toggleBox.HotkeyPressed!(KeyBinding.Parse("NumPad0"));
            using var bitmap = new Bitmap(form.Width, form.Height);
            form.DrawToBitmap(bitmap, new Rectangle(Point.Empty, form.Size));
            bitmap.Save(Path.Combine(AppContext.BaseDirectory, "settings-preview.png"));
            static int Pickers(Control c) => c.Controls.Cast<Control>().Sum(x => (x is ComboBox ? 1 : 0) + Pickers(x));
            Check(Pickers(form) == 1, "Settings has no window pickers, only the layout list: assignment lives in the controls and tray");
            var assigned = manager.Accounts.ToDictionary(p => p.Key, p => p.Value.Handle);
            ((Button)form.Controls.Find("save", true).Single()).PerformClick(); Pump();
            Check(manager.Accounts.Count == assigned.Count && manager.Accounts.All(p => assigned.TryGetValue(p.Key, out var h) && h == p.Value.Handle), "Save & apply leaves every window assignment as it was");
            Check(edited?.DisplayName == AppSettings.DefaultDisplayName && edited.ActiveProfile == "10-man", "Settings editor saves custom name and selected profile");
            Check(edited!.MouseToggleHotkey == "NumPad0" && edited.Current.Slots[0].Hotkey == slotTwoKey && edited.Current.Slots[2].Hotkey == "Ctrl+3" && edited.Current.Slots[3].Hotkey == "Alt+1" && manager.Input.Toggle == KeyBinding.Parse("NumPad0"),
                "Recorded keys save and reach the hook snapshot");
            // The live settings get a copy: the form's working draft never becomes the live object.
            var draft = typeof(SettingsForm).GetField("draft", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic)!.GetValue(form);
            Check(draft != null && !ReferenceEquals(draft, edited) && !ReferenceEquals(draft, manager.Settings), "Saved settings are not the form's working copy");
        }
    }

    private static void HooksGroup(Context context)
    {
        var manager = context.Windows();
        var liveApp = context.LiveApp;
        // Install the actual low-level hook too; key routing above is exercised without synthetic input.
        using (var actualHook = new KeyboardHook(manager, _ => { }, () => { }))
            Check(true, "Native keyboard hook installs and disposes");
        {
            // Production runs MouseTick on the focus worker; a wake must produce a decision without UI pumping.
            var stationary = new Native.Point(-30000, -30000);
            manager.Hover.ReadPointer = () => stationary;
            manager.Swaps.Request(1);
            using var worker = new FocusWorker(manager.Hover.MouseTick, 1000);
            stationary.X++; worker.Wake();
            var deadline = Environment.TickCount64 + 1000;
            while (manager.Hover.MouseDecision != "Outside" && Environment.TickCount64 < deadline) Thread.Sleep(5);
            Check(manager.Hover.MouseDecision == "Outside", "Focus worker evaluates hover on wake, off the UI thread");
            manager.Hover.ReadPointer = context.RealPointer;
        }
        var threadedEvents = 0;
        using (var hookThread = new HookThread(installed => installed.Add(new MouseHook(_ => Interlocked.Increment(ref threadedEvents)))))
        {
            Check(true, "Input hooks install on their own thread");
            if (!liveApp)
            {
                // Block this (UI) thread completely: the hook thread must still receive input.
                var delta = 3;
                for (var attempt = 0; attempt < 30 && Volatile.Read(ref threadedEvents) == 0; attempt++)
                {
                    MoveMouseBy(delta);
                    delta = -delta;
                    Thread.Sleep(20);
                }
                Check(Volatile.Read(ref threadedEvents) > 0, "Hook thread receives mouse input while the UI thread is blocked");
            }
            else results.Add("SKIP: Synthetic pointer movement for the hook thread while user's app is running.");
        }
        var mouseEvents = 0;
        using (var mouseHook = new MouseHook(_ => mouseEvents++))
        {
            Check(true, "Native mouse hook installs and disposes");
            if (!liveApp)
            {
                var delta = 3;
                var attempts = 0;
                // Exercise the hook under the real message loop used in production.
                // SetCursorPos is not a reliable low-level input event source. This
                // test-only movement sends no button/key input and restores the pointer.
                using var hookLoop = new ApplicationContext();
                using var pulse = new System.Windows.Forms.Timer { Interval = 20 };
                pulse.Tick += (_, _) =>
                {
                    if (mouseEvents > 0 || attempts++ >= 30) { hookLoop.ExitThread(); return; }
                    MoveMouseBy(delta);
                    delta = -delta;
                };
                pulse.Start(); Application.Run(hookLoop); pulse.Stop();
                Check(mouseEvents > 0, "Native mouse movement hook delivers events without polling");
            }
            else results.Add("SKIP: Synthetic pointer movement while user's app is running.");
        }
    }

    private static void LiveTrackingGroup(Context context)
    {
        var manager = context.Windows();
        if (context.LiveApp || !manager.Accounts.TryGetValue(1, out var tracked) || !tracked.Valid)
        {
            results.Add("SKIP: Live Windows tracking test while user's app is running.");
            return;
        }
        // End to end with the real system setting: Windows, not the app, activates the hovered client.
        var activateBefore = manager.Hover.ActivateWindow; var appActivations = 0;
        manager.Hover.ActivateWindow = _ => { appActivations++; return false; };
        var working = context.Working;
        using var other = new Form { Text = "Foreground placeholder", StartPosition = FormStartPosition.Manual, Bounds = new Rectangle(working.Right - 260, working.Bottom - 200, 200, 150), ShowInTaskbar = false };
        other.Show(); Native.Activate(other.Handle); Pump();
        Expose(tracked.Handle);
        Native.GetWindowRect(tracked.Handle, out var trackedRect);
        // Start outside the client, as a real sweep from another window does.
        TestNative.SetCursorPos(trackedRect.Left - 40, trackedRect.Top + 30); Pump();
        var marker = Path.Combine(context.Temporary, "live-tracking.restore");
        using (var system = new WindowTracking(marker))
        {
            Check(system.Unavailable == null, $"Live tracking test can record the user's setting ({system.Unavailable})");
            var before = system.Original;
            manager.Hover.SystemTracking = system.Set;
            using (new HookThread(installed => installed.Add(new MouseHook(manager.Hover.PointerMoved))))
            {
                for (var attempt = 0; attempt < 40 && Native.GetForegroundWindow() != tracked.Handle; attempt++)
                {
                    Native.GetCursorPos(out var at);
                    MoveMouseBy(at.X < trackedRect.Left + 40 ? 4 : (attempt % 2 == 0 ? 2 : -2));
                    Pump(25);
                }
                Native.GetCursorPos(out var cursorNow);
                Check(Native.GetForegroundWindow() == tracked.Handle && appActivations == 0, $"Windows' active window tracking focuses the hovered client by itself (tracking={system.Enabled}; input={manager.Input.MouseFocus}/{manager.Input.Paused}/{manager.Input.Editing}; hover={manager.HoverTarget(cursorNow)}; target={tracked.Handle}; managed={manager.IsManaged(tracked.Handle)}; foreground={Native.Title(Native.GetForegroundWindow())}; appActivations={appActivations}; original={system.Original})");
                // Regression: a keyboard swap under the stationary pointer must keep the chosen account
                // focused; Windows' re-check of the window under the pointer must not hand focus back.
                manager.Hover.ActivateWindow = activateBefore;
                var swapTo = manager.Accounts.Where(p => p.Key != 1 && p.Key <= manager.Settings.Current.Slots.Count && p.Value.Valid).Select(p => p.Key).First();
                // Production route: the swap's activation runs on the focus worker.
                using (var worker = new FocusWorker(manager.Hover.MouseTick, 50))
                {
                    manager.Hover.RequestActivation = worker.Run;
                    manager.Swaps.Request(swapTo); Pump(700);
                    Check(Native.GetForegroundWindow() == manager.Accounts[swapTo].Handle,
                        $"Keyboard swap keeps the chosen account focused with Windows tracking on (foreground={Native.Title(Native.GetForegroundWindow())}; expected=account {swapTo})");
                    manager.Swaps.Request(1); Pump(300);
                    manager.Hover.RequestActivation = null;
                }
            }
            manager.Hover.SystemTracking = null;
            system.Dispose();
            using var after = new WindowTracking(marker);
            Check(after.Original == before, "Live tracking test restores the user's system setting");
        }
        Check(!File.Exists(marker), "Live tracking test removes its marker");
        manager.Hover.ActivateWindow = activateBefore;
        Unexpose(tracked.Handle);
    }

    private static void RestoreGroup(Context context)
    {
        results.Add("GROUP: restore");
        var first = context.First;
        context.Dispose();
        Pump();
        Check(Native.GetWindowLongPtr(first, Native.GwlStyle) == context.OriginalStyle, "Exit restores original window style");
        var restored = new Native.Placement { Length = Marshal.SizeOf<Native.Placement>() };
        Native.GetWindowPlacement(first, ref restored);
        Check(restored.Normal.Rectangle == context.InitialPlacement.Normal.Rectangle, "Exit restores original window placement");
    }
}
