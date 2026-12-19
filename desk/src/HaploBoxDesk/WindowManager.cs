using System.Text.RegularExpressions;

namespace HaploBoxDesk;

internal sealed class ManagedWindow
{
    internal required nint Handle;
    internal required int Pid;
    internal required long StartTicks;
    internal required string Title;
    internal required nint OriginalStyle;
    internal required Native.Placement OriginalPlacement;
    internal bool Valid => Native.IsWindow(Handle) && Native.GetWindowThreadProcessId(Handle, out var pid) != 0 && pid == Pid;
}

/// <summary>Immutable state read by the input-hook and focus threads without touching UI-owned collections.</summary>
internal sealed record InputState(IReadOnlyDictionary<nint, int> Managed, IReadOnlyDictionary<nint, int> Numbers, IReadOnlyDictionary<KeyBinding, (int Number, nint Handle)> SwapKeys, KeyBinding Toggle, bool Editing, bool Paused, bool MouseFocus);

/// <summary>
/// Owns client discovery, layout, swaps and hover focus. Threads (see docs/implementation.md,
/// "Current architecture"): the UI thread owns every mutable collection and the swap scheduler;
/// the hook thread calls <see cref="PointerMoved"/>; the focus worker calls <see cref="MouseTick"/>
/// and <see cref="ActivateQueued"/>. Off-UI code reads only the published <see cref="InputState"/>
/// snapshot. The swap scheduler (<see cref="Swaps"/>), hover focus (<see cref="Hover"/>) and the
/// client restart (<see cref="Restart"/>) each own their state; this class owns the accounts,
/// discovery, layout, drift observation, own slots and assignment.
/// </summary>
internal sealed class WindowManager : IDisposable
{
    internal SwapScheduler Swaps { get; }
    internal HoverFocus Hover { get; }
    internal ClientRestart Restart { get; }

    // ---- UI thread only ----
    private AppSettings settings;
    private bool paused, editing;
    private string status = "Waiting for WoW windows";
    private readonly Dictionary<int, (long Created, bool Eligible)> processCache = [];
    private readonly HashSet<(nint Handle, int Pid, long Start)> forgotten = [];
    // Clients outside the active profile that a layout put back already: the next layout leaves them be.
    private readonly HashSet<(nint Handle, int Pid, long Start)> released = [];
    private readonly Func<int, bool>? testProcess;
    private readonly Dictionary<nint, (Rectangle Bounds, long Frame, bool Zoomed, int Slot)> observedDrift = [];
    /// <summary>Separate samples, per client identity, in which the game had put its window frame back.</summary>
    private readonly Dictionary<(nint Handle, int Pid, long Start), int> frameRestored = [];
    /// <summary>Frame-restored samples before a client is reported as a suspected graphics reset.</summary>
    internal const int SuspectGraphicsResetAfter = 2;
    internal AppSettings Settings { get => settings; set { Swaps.Cancel("settings changed"); settings = value; processCache.Clear(); Publish(); } }
    internal Dictionary<int, ManagedWindow> Accounts { get; } = [];
    internal int MainAccount { get; private set; } = 1;
    /// <summary>Each account's own slot when placed by role (RolePlan); null: account n lives in slot n.</summary>
    internal IReadOnlyDictionary<int, int>? Homes { get; private set; }
    private int Home(int account) => Homes != null && Homes.TryGetValue(account, out var home) ? home : account;
    /// <summary>The account whose own slot is the main slot (the leader when placed by role).</summary>
    internal int HomeMain => Homes?.Where(p => p.Value == 1).Select(p => p.Key).FirstOrDefault() is int leader and > 0 ? leader : 1;
    /// <summary>Nothing in progress that a layout change could disturb.</summary>
    internal bool Idle => !Paused && !Editing && Restart.Account == null && Swaps.Settled;
    /// <summary>
    /// Uses new own slots and lays windows out with the home-main account as main, only while idle.
    /// Returns false (and changes nothing) when busy; the caller tries again later.
    /// </summary>
    internal bool SetHomes(IReadOnlyDictionary<int, int>? homes)
    {
        if (RolePlan.Same(homes, Homes)) return true;
        if (!Idle) return false;
        ApplyHomes(homes);
        Changed?.Invoke();
        return true;
    }
    /// <summary>Uses these own slots and lays windows out once; on failure the previous own slots stay.</summary>
    internal void ApplyHomes(IReadOnlyDictionary<int, int>? homes, int? main = null)
    {
        // A by-role layout never starts on top of a swap that is still moving windows.
        if ((homes != null || Homes != null) && !Swaps.Settled)
            throw new InvalidOperationException("A window swap is still settling. Nothing was moved; try again in a moment.");
        var previous = Homes;
        Homes = homes;
        try { ApplyLayout(main ?? HomeMain); }
        catch { Homes = previous; throw; }
    }
    /// <summary>
    /// Saved Settings with their own slots: refused before anything changes while own slots are in use
    /// and a swap is unsettled (replacing Settings cancels swaps, so the check comes first); otherwise
    /// one layout, and on failure the previous settings and own slots come back.
    /// </summary>
    internal void ApplySettings(AppSettings draft, IReadOnlyDictionary<int, int>? homes, Action save)
    {
        if ((homes != null || Homes != null) && !Swaps.Settled)
            throw new InvalidOperationException("A window swap is still settling. Nothing was saved or moved; try again in a moment.");
        var previous = Settings;
        var previousHomes = Homes;
        var main = MainAccount;
        Settings = draft;
        try
        {
            ApplyHomes(homes, draft.ActiveProfile == previous.ActiveProfile && RolePlan.Same(homes, previousHomes) ? main : null);
            save();
        }
        catch
        {
            Settings = previous;
            Homes = previousHomes;
            ApplyLayout(main);
            throw;
        }
    }
    /// <summary>Test seam: throws inside ApplyLayout to exercise rollback.</summary>
    internal Action? FailLayoutForTest;
    internal bool Paused { get => paused; set { if (value) Swaps.CancelQueued("paused"); paused = value; Publish(); } }
    internal bool Editing { get => editing; set { if (value) Swaps.CancelQueued("editing"); editing = value; Publish(); } }
    internal string Status => Hover.Refused ? "Windows refused focus — click a WoW window once, then retry" : Message;
    /// <summary>The restart or layout message, without the focus warning that can override it.</summary>
    internal string Message => Restart.Status ?? status;
    internal void SetStatus(string text) => status = text;
    internal Action? Changed;


    // ---- Published for the hook and focus threads (written on the UI thread) ----
    private volatile InputState input = new(new Dictionary<nint, int>(), new Dictionary<nint, int>(), new Dictionary<KeyBinding, (int, nint)>(), default, false, false, false);
    internal InputState Input => input;

    // ---- Seams shared with the parts: set once by the owner or by tests ----
    internal Func<bool> MouseInputHeld = static () => Native.Down(Keys.LButton) || Native.Down(Keys.RButton) || Native.Down(Keys.MButton) || Native.Down(Keys.XButton1) || Native.Down(Keys.XButton2);
    internal Func<nint, Rectangle?> ReadBounds = static handle => Native.GetWindowRect(handle, out var rect) ? rect.Rectangle : null;




    private static (nint Handle, int Pid, long Start) Identity(ManagedWindow window) => (window.Handle, window.Pid, window.StartTicks);
    internal bool IsForgotten(ManagedWindow window) => forgotten.Contains(Identity(window));
    internal WindowManager(AppSettings settings, Func<int, bool>? testProcess = null)
    {
        this.settings = settings; this.testProcess = testProcess;
        Swaps = new SwapScheduler(this); Hover = new HoverFocus(this); Restart = new ClientRestart(this);
        Publish();
    }

    /// <summary>Republishes the snapshot used off the UI thread. Call after changing accounts or settings.</summary>
    internal void Publish()
    {
        var slots = Settings.Current.Slots;
        var managed = new Dictionary<nint, int>();
        var numbers = new Dictionary<nint, int>();
        var keys = new Dictionary<KeyBinding, (int, nint)>();
        foreach (var pair in Accounts.Where(p => p.Key <= slots.Count))
        {
            managed[pair.Value.Handle] = pair.Value.Pid;
            numbers[pair.Value.Handle] = pair.Key;
            keys[KeyBinding.Parse(slots[pair.Key - 1].Hotkey)] = (pair.Key, pair.Value.Handle);
        }
        input = new InputState(managed, numbers, keys, KeyBinding.Parse(Settings.MouseToggleHotkey), editing, paused, Settings.MouseFocus);
    }

    /// <summary>Status line shown in the controls and tray menu after a layout or swap.</summary>
    internal string LayoutStatus() => $"{Accounts.Count(p => p.Key <= Settings.Current.Slots.Count)} / {Settings.Current.Slots.Count} accounts · {Settings.ActiveProfile}";

    /// <summary>
    /// One line for a running client in the assignment pickers: Newest, then Slot N / Forgotten /
    /// Unassigned, PID and title. Menu callers escape '&amp;' themselves.
    /// </summary>
    internal string Describe(ManagedWindow window, bool newest)
    {
        var assignment = Accounts.FirstOrDefault(p => p.Value.Handle == window.Handle && p.Value.Valid);
        var state = assignment.Value != null ? $"Slot {assignment.Key}" : IsForgotten(window) ? "Forgotten" : "Unassigned";
        return $"{(newest ? "Newest · " : "")}{state} · PID {window.Pid} · {window.Title}";
    }

    internal IReadOnlyList<ManagedWindow> Discover()
    {
        var found = new List<ManagedWindow>();
        var processes = new Dictionary<int, (bool Eligible, long Start)>();
        Native.EnumWindows((window, _) =>
        {
            if (!Native.IsWindowVisible(window) || Native.GetWindow(window, Native.GwOwner) != 0) return true; // owned dialogs are not clients
            if (Native.GetWindowThreadProcessId(window, out var rawPid) == 0) return true; // gone already: no client
            var pid = (int)rawPid;
            if (!processes.TryGetValue(pid, out var info)) processes[pid] = info = ProcessInfo(pid);
            if (!info.Eligible) return true;
            var placement = new Native.Placement { Length = System.Runtime.InteropServices.Marshal.SizeOf<Native.Placement>() };
            if (!Native.GetWindowPlacement(window, ref placement)) return true;
            // A just-created visible window can briefly report SW_HIDE during startup.
            // Restoring that transitional state would hide the window when forgotten.
            if (placement.ShowCmd == 0) placement.ShowCmd = Native.SwShowNormal;
            found.Add(new ManagedWindow
            {
                Handle = window,
                Pid = pid,
                StartTicks = info.Start,
                Title = Native.Title(window),
                OriginalStyle = Native.GetWindowLongPtr(window, Native.GwlStyle),
                OriginalPlacement = placement
            });
            return true;
        }, 0);
        foreach (var stale in processCache.Keys.Where(pid => !processes.ContainsKey(pid)).ToArray()) processCache.Remove(stale);
        return found.OrderBy(w => w.StartTicks).ThenBy(w => w.Handle).ToList();
    }

    // Process.GetProcessById(...).ProcessName snapshots every process on the system per call.
    // Instead open each window's process once per scan and reuse its eligibility while the
    // creation time (which also guards against PID reuse) is unchanged.
    private (bool Eligible, long Start) ProcessInfo(int pid)
    {
        var handle = Native.OpenProcess(Native.ProcessQueryLimitedInformation, false, pid);
        if (handle == 0) return (false, 0);
        try
        {
            if (!Native.GetProcessTimes(handle, out var created, out _, out _, out _)) return (false, 0);
            var start = DateTime.FromFileTimeUtc(created).Ticks;
            if (processCache.TryGetValue(pid, out var cached) && cached.Created == created) return (cached.Eligible, cached.Eligible ? start : 0);
            var eligible = testProcess?.Invoke(pid) ?? (Native.ProcessName(handle) is { } name && Settings.ProcessNames.Contains(name, StringComparer.OrdinalIgnoreCase));
            processCache[pid] = (created, eligible);
            return (eligible, eligible ? start : 0);
        }
        finally { Native.CloseHandle(handle); }
    }

    internal void Rescan()
    {
        if (Editing) return;
        try { RescanCore(); } finally { Publish(); }
    }
    private void RescanCore()
    {
        forgotten.RemoveWhere(id => !Native.IsWindow(id.Handle) || Native.GetWindowThreadProcessId(id.Handle, out var pid) == 0 || pid != id.Pid);
        Restart.Refresh();
        var restarting = Restart.Account != null;
        var candidates = Discover().Where(w => !IsForgotten(w)).ToList();
        candidates.RemoveAll(Restart.Holds);
        var changed = false;
        var added = new List<int>();
        foreach (var pair in Accounts.ToArray())
        {
            // Do not recycle account numbers when another account exits.
            if (!candidates.Any(w => w.Handle == pair.Value.Handle && w.Pid == pair.Value.Pid && w.StartTicks == pair.Value.StartTicks))
            {
                if (pair.Value.Valid) Restore(pair.Value);
                Accounts.Remove(pair.Key);
                // During a restart nothing else moves, so the main account stays as it was.
                if (MainAccount == pair.Key && !restarting) MainAccount = HomeMain;
                changed = true;
            }
        }
        // A window titled "WoW <n>" (1 to 10) takes account n when that is free; the rest take free slots in order.
        var unassigned = candidates.Where(w => Accounts.Values.All(a => a.Handle != w.Handle)).ToList();
        if (restarting) Restart.TakeFresh(unassigned);
        foreach (var window in unassigned.ToArray())
        {
            var match = Regex.Match(window.Title, @"^WoW\s*(\d+)$", RegexOptions.IgnoreCase);
            if (match.Success && int.TryParse(match.Groups[1].Value, out var number) && number is >= 1 and <= 10 && !Accounts.ContainsKey(number) && number != Restart.Account)
            {
                Accounts[number] = window;
                unassigned.Remove(window);
                added.Add(number);
                changed = true;
            }
        }
        foreach (var window in unassigned)
        {
            var free = Enumerable.Range(1, Settings.Current.Slots.Count).FirstOrDefault(n => !Accounts.ContainsKey(n) && n != Restart.Account);
            if (free == 0) break;
            Accounts[free] = window;
            added.Add(free);
            changed = true;
        }
        if (changed)
        {
            // While a restart is pending (or completed in this scan) only newly assigned clients
            // are placed: a full layout pass would write to every other client, including one
            // whose graphics device is failing.
            if (!Paused)
            {
                if (restarting) foreach (var account in added) PlaceAccount(account, Accounts[account]);
                else ApplyLayout();
            }
            Changed?.Invoke();
        }
    }

    // Every account returns to its own slot; the main account's own slot goes to whoever owns slot 1.
    internal int SlotFor(int account, int main) => account == main ? 1 : Home(account) == 1 ? Home(main) : Home(account);
    /// <summary>Thread-safe: checks the published snapshot and that the HWND still belongs to the same process.</summary>
    internal bool IsManaged(nint window) =>
        window != 0 && input.Managed.TryGetValue(window, out var pid) && Native.GetWindowThreadProcessId(window, out var actual) != 0 && actual == pid;
    internal nint HoverTarget(Native.Point point)
    {
        var root = Native.RootAt(point);
        return IsManaged(root) ? root : 0;
    }
    /// <summary>An explicit layout: cancels swaps, writes styles and puts every client in its slot.</summary>
    internal void ApplyLayout(int? main = null) => Layout(main, null, null);
    /// <summary>
    /// The scheduler's swap <paramref name="swapId"/>: moves only the clients whose slot changes, writes
    /// no styles, through the scheduler's asynchronous path. Returns the moves it issued.
    /// </summary>
    internal (nint Handle, Rectangle Bounds)[] MoveForSwap(int main, long swapId)
    {
        var moves = new List<(nint Handle, Rectangle Bounds)>();
        Layout(main, swapId, moves);
        return [.. moves];
    }
    private void Layout(int? main, long? swapId, List<(nint Handle, Rectangle Bounds)>? moves)
    {
        var swapOnly = swapId != null;
        if (!swapOnly) Swaps.Cancel("explicit layout");
        var targetMain = main ?? MainAccount;
        // Style is recorded only where this call changed it; bounds are null when unreadable.
        var rollback = new List<(ManagedWindow Window, nint? Style, Rectangle? Bounds)>();
        try
        {
            FailLayoutForTest?.Invoke();
            released.RemoveWhere(id => !Accounts.Values.Any(w => Identity(w) == id));
            foreach (var pair in Accounts)
            {
                var window = pair.Value;
                if (!window.Valid) continue;
                if (swapOnly && (pair.Key > Settings.Current.Slots.Count || SlotFor(pair.Key, MainAccount) == SlotFor(pair.Key, targetMain))) continue;
                if (pair.Key > Settings.Current.Slots.Count)
                {
                    if (released.Add(Identity(window))) Restore(window);
                    continue;
                }
                released.Remove(Identity(window));
                var slot = SlotFor(pair.Key, targetMain);
                if (slot < 1 || slot > Settings.Current.Slots.Count) continue;
                var bounds = Settings.Current.Slots[slot - 1].Bounds;
                if (!swapOnly) { Place(window, bounds, rollback); continue; }
                Rectangle? before = Native.GetWindowRect(window.Handle, out var rect) ? rect.Rectangle : null;
                rollback.Add((window, null, before));
                if (Native.IsIconic(window.Handle)) Native.ShowWindow(window.Handle, Native.SwShowNoActivate);
                Swaps.Trace($"Swap #{swapId} move: account {pair.Key}, PID {window.Pid}, {before?.ToString() ?? "unreadable"} -> {bounds}, style 0x{(long)Native.GetWindowLongPtr(window.Handle, Native.GwlStyle):X8}.");
                Swaps.PositionWindow(window.Handle, bounds);
                moves?.Add((window.Handle, bounds));
            }
            MainAccount = targetMain;
            if (!swapOnly) observedDrift.Clear();
            status = LayoutStatus();
        }
        catch
        {
            // A swap never writes styles, so its rollback moves geometry back through the same
            // asynchronous, frame-preserving path. Explicit layouts restore what they changed.
            foreach (var item in rollback.Where(r => r.Window.Valid))
            {
                try
                {
                    if (item.Style is { } style) Native.SetWindowLongPtr(item.Window.Handle, Native.GwlStyle, style);
                    if (item.Bounds is not { } bounds) continue;
                    if (swapOnly) Swaps.PositionWindow(item.Window.Handle, bounds);
                    else Native.Position(item.Window.Handle, bounds, frameChanged: item.Style != null);
                }
                catch { /* keep the original failure */ }
            }
            throw;
        }
        finally { Publish(); }
    }
    /// <summary>
    /// Ends a pause: attaches the clients that changed meanwhile and lays every client out again, unless a
    /// restart is pending: then, as in any rescan during a restart, only newly attached clients are placed.
    /// </summary>
    internal void Resume()
    {
        var restarting = Restart.Account != null;   // a rescan below may complete it
        Paused = false;
        Rescan();
        if (!restarting) ApplyLayout();
    }
    internal void ResetLayout() { Restart.RequireNone("reapplying the layout"); ApplyLayout(HomeMain); Changed?.Invoke(); }
    /// <summary>
    /// Reports game-driven layout changes without touching client geometry or styles.
    /// Automatic frame/size corrections can cause WoW to repeatedly resize itself.
    /// UI thread only; explicit swaps and layout actions own all placement writes.
    /// </summary>
    internal void ObserveLayout()
    {
        if (Paused || Editing || MouseInputHeld() || Swaps.LayoutSettling()) return;
        foreach (var stale in observedDrift.Keys.Where(h => !Accounts.Values.Any(w => w.Handle == h)).ToArray()) observedDrift.Remove(stale);
        foreach (var stale in frameRestored.Keys.Where(id => !Accounts.Values.Any(w => Identity(w) == id)).ToArray()) frameRestored.Remove(stale);
        foreach (var pair in Accounts)
        {
            var window = pair.Value;
            if (pair.Key > Settings.Current.Slots.Count || !window.Valid) continue;
            if (Native.IsIconic(window.Handle) || Native.IsHungAppWindow(window.Handle)) continue;
            var slot = SlotFor(pair.Key, MainAccount);
            if (slot < 1 || slot > Settings.Current.Slots.Count) continue;
            var bounds = Settings.Current.Slots[slot - 1].Bounds;
            if (ReadBounds(window.Handle) is not { } actual) continue;
            var style = (long)Native.GetWindowLongPtr(window.Handle, Native.GwlStyle);
            var frame = (long)DesiredStyle(window, (nint)style) & Native.BorderMask;
            var zoomed = Native.IsZoomed(window.Handle);
            var styleWrong = (style & Native.BorderMask) != frame;
            if (actual == bounds && !styleWrong && !zoomed)
            {
                observedDrift.Remove(window.Handle);
                continue;
            }
            // WoW puts its frame back when it recreates its window, as after a DX12 device loss.
            // Frame bits alone do not prove that, so it is reported only once two separate
            // samples (timer ticks) have seen it, whether or not the drift changed in between.
            if (Settings.Borderless && (style & Native.BorderMask) != 0)
            {
                var count = frameRestored[Identity(window)] = frameRestored.GetValueOrDefault(Identity(window)) + 1;
                if (count == SuspectGraphicsResetAfter)
                {
                    Program.LogLine($"Account {pair.Key}, PID {window.Pid}: the game's window frame was back in {count} separate samples. Suspected graphics reset; Restart client may help. No automatic correction.");
                    Changed?.Invoke();
                }
            }
            var observation = (actual, style & Native.BorderMask, zoomed, slot);
            if (observedDrift.TryGetValue(window.Handle, out var previous) && previous == observation) continue;
            observedDrift[window.Handle] = observation;
            Program.LogLine($"Observed layout drift: account {pair.Key}, PID {window.Pid}, main {MainAccount}, slot {slot}: {actual} style 0x{style:X8}{(zoomed ? " maximized" : "")}; expected {bounds}. No automatic correction.");
        }
    }
    /// <summary>Switches layout and own slots together (null: account slots), so windows move once.</summary>
    internal void SwitchProfile(string name, IReadOnlyDictionary<int, int>? homes = null)
    {
        Restart.RequireNone("switching profiles");
        var previous = Settings.ActiveProfile;
        Settings.ActiveProfile = name;
        try { ApplyHomes(homes); }
        catch { Settings.ActiveProfile = previous; throw; }
        Rescan();
        Changed?.Invoke();
    }
    internal void Assign(int account, nint handle)
    {
        if (account < 1 || account > Settings.Current.Slots.Count) throw new ArgumentOutOfRangeException(nameof(account), "Choose a slot in the active layout.");
        Restart.RequireNone("assigning windows");
        var other = Accounts.FirstOrDefault(p => p.Value.Handle == handle);
        var window = other.Value ?? Discover().FirstOrDefault(w => w.Handle == handle)
            ?? throw new InvalidOperationException("That window has closed.");
        if (!window.Valid) throw new InvalidOperationException("That window has closed. Reopen settings to refresh the list.");
        Accounts.TryGetValue(account, out var displaced);
        if (displaced?.Handle == handle) return;
        if (displaced?.Valid != true) displaced = null;
        forgotten.Remove(Identity(window));
        if (other.Value != null) Accounts.Remove(other.Key);
        if (displaced != null && displaced.Handle != handle)
        {
            if (other.Value != null) Accounts[other.Key] = displaced;
            else { forgotten.Add(Identity(displaced)); Restore(displaced); }
        }
        Accounts[account] = window;
        ResetLayout();
    }
    internal bool Forget(int account)
    {
        Restart.RequireNone("forgetting a window");
        if (!Accounts.Remove(account, out var window)) return false;
        forgotten.Add(Identity(window));
        Restore(window);
        ResetLayout();
        return true;
    }
    /// <summary>True once the game has put its frame back in repeated drift observations (see ObserveLayout).</summary>
    internal bool GraphicsResetSuspected(ManagedWindow window) => frameRestored.GetValueOrDefault(Identity(window)) >= SuspectGraphicsResetAfter;
    private const long StateBits = Native.WsMinimize | Native.WsMaximize;
    /// <summary>
    /// The window style a placed client should have: its own, without the frame when borderless. The
    /// minimize and maximize bits are the window's current state, which only ShowWindow changes.
    /// </summary>
    private nint DesiredStyle(ManagedWindow window, nint current)
    {
        var style = (long)window.OriginalStyle & ~StateBits;
        if (Settings.Borderless) style &= ~Native.BorderMask;
        return (nint)(style | ((long)current & StateBits));
    }
    /// <summary>
    /// Writes the placed style, shows a minimized client and moves it into bounds; rollback, when given,
    /// gets the style it replaced (null when unchanged) and the bounds it had.
    /// </summary>
    private void Place(ManagedWindow window, Rectangle bounds, List<(ManagedWindow Window, nint? Style, Rectangle? Bounds)>? rollback)
    {
        Rectangle? before = Native.GetWindowRect(window.Handle, out var rect) ? rect.Rectangle : null;
        var style = Native.GetWindowLongPtr(window.Handle, Native.GwlStyle);
        var desired = DesiredStyle(window, style);
        var styleChanged = style != desired;
        rollback?.Add((window, styleChanged ? style : null, before));
        if (styleChanged) Native.SetWindowLongPtr(window.Handle, Native.GwlStyle, desired);
        if (Native.IsIconic(window.Handle)) Native.ShowWindow(window.Handle, Native.SwShowNoActivate);
        if (styleChanged || before != bounds) Native.Position(window.Handle, bounds, styleChanged);
    }
    /// <summary>Puts one client in its current slot, as an explicit layout would, without touching any other.</summary>
    internal void PlaceAccount(int account, ManagedWindow window)
    {
        if (account > Settings.Current.Slots.Count || !window.Valid) return;
        Place(window, Settings.Current.Slots[SlotFor(account, MainAccount) - 1].Bounds, null);
    }
    internal void SaveCurrentPositions()
    {
        var draft = Settings.Copy();
        foreach (var pair in Accounts.Where(p => p.Key <= Settings.Current.Slots.Count && p.Value.Valid))
        {
            if (Native.IsIconic(pair.Value.Handle)) throw new InvalidOperationException("Restore minimized WoW windows before saving the layout.");
            if (!Native.GetWindowRect(pair.Value.Handle, out var rectangle)) throw new InvalidOperationException("Could not read a game window position.");
            var slot = draft.Current.Slots[SlotFor(pair.Key, MainAccount) - 1];
            slot.X = rectangle.Left; slot.Y = rectangle.Top;
            slot.Width = rectangle.Right - rectangle.Left; slot.Height = rectangle.Bottom - rectangle.Top;
        }
        draft.Validate(); Settings = draft;
    }

    private static void Restore(ManagedWindow window)
    {
        if (!window.Valid) return;
        var state = (long)Native.GetWindowLongPtr(window.Handle, Native.GwlStyle) & StateBits;
        Native.SetWindowLongPtr(window.Handle, Native.GwlStyle, (nint)(((long)window.OriginalStyle & ~StateBits) | state));
        Native.SetWindowPos(window.Handle, 0, 0, 0, 0, 0, Native.NoActivate | Native.NoZOrder | Native.FrameChanged | Native.SwpNoSize | Native.SwpNoMove);
        var placement = window.OriginalPlacement;
        Native.SetWindowPlacement(window.Handle, ref placement);
        if (((long)window.OriginalStyle & Native.WsVisible) != 0 && !Native.IsWindowVisible(window.Handle))
            Native.ShowWindow(window.Handle, placement.ShowCmd switch
            {
                Native.SwShowMinimized => Native.SwShowMinNoActive,
                Native.SwShowMaximized => Native.SwShowMaximized,
                _ => Native.SwShowNa,
            });
    }
    public void Dispose() { Restart.End("exit"); Swaps.Cancel("exit"); foreach (var window in Accounts.Values) Restore(window); Accounts.Clear(); }
}
