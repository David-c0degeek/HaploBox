using System.Diagnostics;

namespace HaploBoxDesk;

/// <summary>
/// Hover focus. <see cref="PointerMoved"/> runs in the low-level mouse hook and owns Windows' active
/// window tracking (trackingLock); <see cref="MouseTick"/> and <see cref="ActivateQueued"/> run on the
/// focus worker (focusLock); the UI thread comes in only through the swap scheduler
/// (<see cref="AnchorForSwap"/>, <see cref="Hold"/>, <see cref="ActivateForSwap"/>, <see cref="DropQueued"/>).
/// </summary>
internal sealed class HoverFocus(WindowManager owner)
{
    // ---- Windows tracking gate: guarded by trackingLock (hook thread; UI thread in HoldTracking) ----
    // Holders keep the lock only for these fields plus one SystemParametersInfo call: no window
    // reads, rectangle reads or I/O, so the hook never waits behind slow work.
    private readonly object trackingLock = new();
    private Native.Point? trackingHeldAt;
    /// <summary>Written under trackingLock; read without it by the focus worker (grace period).</summary>
    private volatile bool trackingOn;

    // ---- Mouse input count: written by the hook thread, read by any thread (Interlocked) ----
    private long inputCount;
    /// <summary>Mouse moves the hook has seen; a cursor moved by a client or by SetCursorPos does not count.</summary>
    internal long InputCount => Interlocked.Read(ref inputCount);

    // ---- Hover decisions: guarded by focusLock (focus worker; UI thread in StartSwap) ----
    private readonly object focusLock = new();
    private long hoverSince;
    private Native.Point? mouseAtSwap;
    private nint lastHover;
    private long retryFocusAfter;
    private volatile bool focusRefused;
    /// <summary>Last hover decision, for tests and diagnostics (focus worker).</summary>
    internal string MouseDecision { get; private set; } = "Idle";
    /// <summary>Raised on the thread that activated a window; owners must marshal UI work.</summary>
    internal Action? FocusWarningChanged;
    internal bool Refused => focusRefused;

    // ---- Seams: set once by the owner or by tests ----
    internal Func<Native.Point?> ReadPointer = static () => Native.GetCursorPos(out var point) ? point : null;
    /// <summary>Performs one activation; production calls it only on the focus worker.</summary>
    internal Func<nint, bool> ActivateWindow = Native.Activate;
    /// <summary>
    /// Queues a UI-thread activation job (keyboard swap, Make main) on the focus worker so a busy
    /// game cannot stall the UI thread. Null activates synchronously (tests without a worker).
    /// </summary>
    internal Action<Action>? RequestActivation;
    /// <summary>Bumped whenever swaps are cancelled (explicit layout, settings, profile, failure, exit); stale queued activations are dropped.</summary>
    private long activationGeneration;
    internal long ActivationGeneration => Interlocked.Read(ref activationGeneration);
    /// <summary>Turns Windows' active window tracking on or off and reports success; null leaves the system untouched.</summary>
    internal Func<bool, bool>? SystemTracking;
    /// <summary>How long Windows gets to activate a hovered window before the app does it itself.</summary>
    internal int TrackingGraceMs = 150;

    /// <summary>
    /// Runs in the low-level mouse hook, before Windows processes the movement: Windows'
    /// own tracking is on only while the new position is over an exposed managed window,
    /// so it can never activate another app. Window and rectangle reads happen before
    /// trackingLock; the locked section only rechecks published state and makes one system call.
    /// </summary>
    internal void PointerMoved(Native.Point point)
    {
        Interlocked.Increment(ref inputCount);
        if (SystemTracking is not { } setTracking) return;
        var state = owner.Input;
        var settlingNow = owner.Swaps.LayoutSettling();
        var wanted = !settlingNow && state.MouseFocus && !state.Paused && !state.Editing && !owner.MouseInputHeld() && owner.HoverTarget(point) != 0;
        lock (trackingLock)
        {
            // LayoutSettling() already cleared a finished settle, so a non-null value here is a swap
            // published since the read above: keep tracking off without reading rectangles again.
            if (settlingNow || owner.Swaps.Published)
            {
                if (trackingOn) { setTracking(false); trackingOn = false; }
                return;
            }
            if (trackingHeldAt is { } held)
            {
                if (held.X == point.X && held.Y == point.Y) return;
                trackingHeldAt = null;
            }
            if (wanted == trackingOn) return;
            // A refused change (tracking failed or unavailable) leaves hover to the app's own activation.
            trackingOn = setTracking(wanted) && wanted;
        }
    }
    /// <summary>UI thread, a swap starting: where the pointer is, which hover focus then leaves alone until it moves.</summary>
    internal Native.Point? AnchorForSwap()
    {
        lock (focusLock) { var anchor = mouseAtSwap = ReadPointer(); lastHover = 0; return anchor; }
    }
    /// <summary>UI thread: turns Windows' tracking off until the pointer leaves <paramref name="anchor"/>.</summary>
    internal void Hold(Native.Point? anchor)
    {
        if (SystemTracking is not { } setTracking) return;
        lock (trackingLock)
        {
            trackingHeldAt = anchor ?? new Native.Point(int.MinValue, int.MinValue);
            if (!trackingOn) return;
            setTracking(false);
            trackingOn = false;
        }
    }
    /// <summary>Hover-focus decision. Thread-safe; production calls it on the focus worker so slow activation never delays input hooks.</summary>
    internal void MouseTick()
    {
        var state = owner.Input;
        if (state.Paused || state.Editing || !state.MouseFocus) { MouseDecision = "Paused"; return; }
        // Do not transfer a held mouse button to another game window mid-drag.
        if (owner.MouseInputHeld()) { MouseDecision = "Held input"; return; }
        if (ReadPointer() is not { } point) { MouseDecision = "No cursor"; return; }
        if (owner.Swaps.LayoutSettling()) { MouseDecision = "Layout settling"; return; }
        nint target;
        bool focused;
        lock (focusLock)
        {
            if (mouseAtSwap is { } anchor && point.X == anchor.X && point.Y == anchor.Y) { MouseDecision = "Stationary after swap"; return; }
            mouseAtSwap = null;
            target = owner.HoverTarget(point);
            if (target == 0) { MouseDecision = "Outside"; lastHover = 0; return; }
            focused = Native.GetForegroundWindow() == target;
            if (target != lastHover) hoverSince = Environment.TickCount64;
            if (focused) MouseDecision = "Already focused";
            // Windows' tracking normally activates the window first; step in only if it did not.
            else if (trackingOn && Environment.TickCount64 - hoverSince < TrackingGraceMs) { MouseDecision = "Windows tracking"; lastHover = target; return; }
            else if (target == lastHover && Environment.TickCount64 < retryFocusAfter) { MouseDecision = "Throttled"; return; }
            else
            {
                MouseDecision = $"Activating {target}";
                retryFocusAfter = Environment.TickCount64 + 25;
            }
            lastHover = target;
        }
        if (focused) { SetFocusRefused(false); return; }
        if (trackingOn) Program.LogLine($"Windows tracking did not activate account {(owner.Input.Numbers.TryGetValue(target, out var n) ? n : 0)} within {TrackingGraceMs} ms; activating directly.");
        Activate(target);
    }
    /// <summary>
    /// Focus worker: runs an activation queued by <see cref="RequestActivation"/>. Revalidates the
    /// target against the current snapshot and the generation captured at request time, because
    /// pause, Settings, a reassignment, an explicit layout or a profile switch may have happened
    /// while the worker was busy.
    /// </summary>
    internal void ActivateQueued(nint target, long generation)
    {
        var state = owner.Input;
        if (state.Paused || state.Editing || generation != ActivationGeneration || !owner.IsManaged(target)) return;
        Activate(target);
    }
    /// <summary>UI thread, a swap: activates the new main on the focus worker when there is one, else at once.</summary>
    internal void ActivateForSwap(nint handle)
    {
        if (RequestActivation is { } queue) { var generation = ActivationGeneration; queue(() => ActivateQueued(handle, generation)); }
        else Activate(handle);
    }
    /// <summary>Swaps were cancelled: activations queued before now are dropped when the worker reaches them.</summary>
    internal void DropQueued() => Interlocked.Increment(ref activationGeneration);
    private void Activate(nint target)
    {
        if (Native.GetForegroundWindow() == target) return;
        var timer = Stopwatch.StartNew();
        var activated = ActivateWindow(target);
        // Timing evidence for clients that answer focus slowly; normal activation stays silent.
        if (timer.ElapsedMilliseconds >= Native.SlowActivationMs)
        {
            var state = owner.Input;
            var account = state.Numbers.TryGetValue(target, out var number) ? $"account {number}" : "unassigned window";
            var pid = state.Managed.TryGetValue(target, out var id) ? id : 0;
            Program.LogLine($"Focus {(activated ? "took" : "failed after")} {timer.ElapsedMilliseconds} ms: {account}, PID {pid}, \"{Native.Title(target)}\"");
        }
        SetFocusRefused(!activated);
    }
    private void SetFocusRefused(bool refused)
    {
        if (focusRefused == refused) return;
        focusRefused = refused;
        FocusWarningChanged?.Invoke();
    }
}
