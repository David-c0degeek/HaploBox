namespace HaploBoxDesk;

/// <summary>
/// Window swaps: queues account selections and observes their moves until they settle. UI thread
/// only (25 ms timer), except the published settling state, which the hook thread and the focus
/// worker read through <see cref="Published"/> and <see cref="LayoutSettling"/>.
/// </summary>
internal sealed class SwapScheduler(WindowManager owner)
{
    private sealed record SwapRequest(long Id, int Account, ManagedWindow Window, long RequestedAt, bool RequireGameForeground);
    private sealed class SwapTransition(SwapRequest request, long startedAt, (nint Handle, Rectangle Bounds)[] targets)
    {
        internal readonly SwapRequest Request = request;
        internal readonly long StartedAt = startedAt;
        internal readonly (nint Handle, Rectangle Bounds)[] Targets = targets;
        internal readonly Dictionary<nint, Rectangle?> Observed = [];
        internal long? AtTargetSince;
        internal bool TimedOut;
    }
    private SwapTransition? activeSwap;
    private SwapRequest? queuedSwap;
    private long swapSequence;
    internal int QuietMs = 50;
    internal int TimeoutMs = 2000;
    /// <summary>Test seam: pretends a swap is still settling.</summary>
    internal bool SettlingForTest;
    /// <summary>No swap queued, moving or settling.</summary>
    internal bool Settled => activeSwap == null && queuedSwap == null && !swapWaiting && !SettlingForTest;

    // ---- Published for the hook and focus threads (written on the UI thread) ----
    /// <summary>After a swap, windows still on their way to new slots; null targets = not yet issued.</summary>
    private sealed record Settling(long Deadline, (nint Handle, Rectangle Bounds)[]? Targets);
    /// <summary>Written by the UI thread; cleared by any thread with a compare-exchange once settled.</summary>
    private volatile Settling? settling;
    private volatile bool swapWaiting;
    /// <summary>Upper bound for suppressing hover focus; the swap scheduler has a separate, longer timeout.</summary>
    internal int SettleTimeoutMs = 1000;

    // ---- Seams: set once by the owner or by tests ----
    internal Func<long> Clock = static () => Environment.TickCount64;
    internal Func<nint> ReadForeground = Native.GetForegroundWindow;
    internal Action<nint, Rectangle> PositionWindow = static (h, b) => Native.Position(h, b, frameChanged: false, asynchronous: true);
    internal Action<string> Trace = Program.LogLine;

    /// <summary>Lock-free: a swap has published its settling state. Reads no windows, so it is safe under trackingLock.</summary>
    internal bool Published => settling != null;

    internal bool Request(int account, bool requireGameForeground = false)
    {
        if (owner.Paused || owner.Editing || account < 1 || account > owner.Settings.Current.Slots.Count || !owner.Accounts.TryGetValue(account, out var window) || !window.Valid) return false;
        var request = new SwapRequest(++swapSequence, account, window, Clock(), requireGameForeground);
        Trace($"Swap #{request.Id} requested: account {account}, PID {window.Pid}, current main {owner.MainAccount}.");
        if (activeSwap is { } active)
        {
            if (active.TimedOut)
            {
                Trace($"Swap #{request.Id} rejected: swap #{active.Request.Id} still has unsettled moves after timeout.");
                return false;
            }
            Trace($"Swap #{request.Id} queued behind #{active.Request.Id}; replaces {(queuedSwap is { } queued ? $"#{queued.Id}" : "none")}.");
            queuedSwap = request;
            return true;
        }
        StartSwap(request);
        return true;
    }
    private bool RequestValid(SwapRequest request) => !owner.Paused && !owner.Editing
        && request.Account <= owner.Settings.Current.Slots.Count
        && owner.Accounts.TryGetValue(request.Account, out var current)
        && ReferenceEquals(current, request.Window) && current.Valid
        && (!request.RequireGameForeground || owner.IsManaged(ReadForeground()));

    private void StartSwap(SwapRequest request)
    {
        if (!RequestValid(request)) { Trace($"Swap #{request.Id} cancelled: target unavailable or management suspended."); return; }
        var startedAt = Clock();
        Trace($"Swap #{request.Id} starting: main {owner.MainAccount} -> {request.Account}, queued {startedAt - request.RequestedAt} ms.");
        var anchor = owner.Hover.AnchorForSwap();
        // Activating the new main reorders windows, and Windows then re-checks the window under the
        // stationary pointer: still the old main. With tracking on it would take focus straight back,
        // and keep it as it shrinks into the new main's old slot. Hold tracking off until the mouse moves.
        // Games apply the asynchronous resize a frame or more later; until then the old main is
        // still the big window under the pointer, and any hover focus would hand it focus again.
        // Both holds are in place before the activation request reaches the focus worker.
        settling = new Settling(Environment.TickCount64 + SettleTimeoutMs, null);
        try
        {
            owner.Hover.Hold(anchor);
            owner.Hover.ActivateForSwap(request.Window.Handle);
            var targets = owner.MoveForSwap(request.Account, request.Id);
            activeSwap = targets.Length == 0 ? null : new SwapTransition(request, startedAt, targets);
            swapWaiting = activeSwap != null;
            settling = new Settling(Environment.TickCount64 + SettleTimeoutMs, targets);
            Trace($"Swap #{request.Id} issued: {targets.Length} moves, main {owner.MainAccount}, {Clock() - startedAt} ms since start.");
        }
        catch
        {
            Cancel($"swap #{request.Id} failed");
            throw;
        }
        owner.Changed?.Invoke();
    }

    /// <summary>UI-thread poll: observes moves, then starts at most one latest queued selection. Never repairs drift.</summary>
    internal void Process()
    {
        if (activeSwap is not { } active) return;
        var now = Clock();
        var allAtTarget = true;
        foreach (var target in active.Targets)
        {
            // An HWND disappearing or changing owners must not release a deferred account selection.
            if (!owner.Accounts.Values.Any(w => w.Handle == target.Handle && w.Valid))
            {
                Cancel($"swap #{active.Request.Id} lost a managed window");
                return;
            }
            var actual = owner.ReadBounds(target.Handle);
            if (!active.Observed.TryGetValue(target.Handle, out var before) || before != actual)
            {
                active.Observed[target.Handle] = actual;
                Trace($"Swap #{active.Request.Id} observed HWND {target.Handle}: {actual?.ToString() ?? "unavailable"}, expected {target.Bounds}, elapsed {now - active.StartedAt} ms.");
            }
            allAtTarget &= actual == target.Bounds;
        }
        if (allAtTarget) active.AtTargetSince ??= now;
        else active.AtTargetSince = null;
        if (active.AtTargetSince is { } since && now - since >= QuietMs)
        {
            Trace($"Swap #{active.Request.Id} geometry settled: main {owner.MainAccount}, elapsed {now - active.StartedAt} ms, quiet {now - since} ms{(active.TimedOut ? ", after timeout; no queued replay" : "")}.");
            activeSwap = null;
            swapWaiting = false;
            if (active.TimedOut)
            {
                owner.SetStatus(owner.LayoutStatus());
                owner.Changed?.Invoke();
            }
            var next = queuedSwap;
            queuedSwap = null;
            if (next != null) StartSwap(next);
        }
        else if (!active.TimedOut && now - active.StartedAt >= TimeoutMs)
        {
            active.TimedOut = true;
            CancelQueued($"swap #{active.Request.Id} timed out");
            owner.SetStatus("Swap did not settle — further swaps wait for the pending moves; no automatic resize retry");
            Trace($"Swap #{active.Request.Id} timed out after {now - active.StartedAt} ms; blocking new swaps until its geometry settles. No resize retry.");
            owner.Changed?.Invoke();
        }
    }
    internal void CancelQueued(string reason)
    {
        if (queuedSwap is { } queued) Trace($"Swap #{queued.Id} cancelled: {reason}.");
        queuedSwap = null;
    }
    internal void Cancel(string reason)
    {
        CancelQueued(reason);
        if (activeSwap is { } active) Trace($"Swap #{active.Request.Id} observation cancelled: {reason}.");
        activeSwap = null;
        swapWaiting = false;
        settling = null;
        owner.Hover.DropQueued();
    }
    /// <summary>
    /// True while windows moved by the last swap have not reached their new slots, capped at
    /// <see cref="SettleTimeoutMs"/> (thread-safe). Clears the settling state once it is over,
    /// so it is a query with a side effect. Reads window rectangles: never call it under trackingLock.
    /// </summary>
    internal bool LayoutSettling()
    {
        var current = settling;
        if (current == null) return false;
        var done = Environment.TickCount64 >= current.Deadline
            || !swapWaiting && current.Targets is { } targets && targets.All(t => !Native.IsWindow(t.Handle) || owner.ReadBounds(t.Handle) == t.Bounds);
        if (done) Interlocked.CompareExchange(ref settling, null, current);
        return !done;
    }
}
