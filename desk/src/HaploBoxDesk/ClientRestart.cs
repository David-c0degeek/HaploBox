namespace HaploBoxDesk;

/// <summary>
/// Client restart: UI thread only, one reservation at a time (see "Current architecture" in
/// docs/implementation.md). Desk closes the client; the user starts WoW again and logs in.
/// </summary>
internal sealed class ClientRestart(WindowManager owner)
{
    private sealed class PendingRestart(int account, ManagedWindow old, nint process, long since, long closedAt)
    {
        internal readonly int Account = account;
        internal readonly ManagedWindow Old = old;
        /// <summary>Held open until the reservation ends, so the PID cannot be reused under it.</summary>
        internal readonly nint Process = process;
        /// <summary>UTC ticks, the same clock as <see cref="ManagedWindow.StartTicks"/>.</summary>
        internal readonly long Since = since;
        internal readonly long ClosedAt = closedAt;
        internal long? ExitedAt;
        internal bool ForceOffered;
    }
    private PendingRestart? restart;
    /// <summary>How long the old client gets to close before the user is asked to end it.</summary>
    internal int ForceAfterMs = 20000;
    /// <summary>How long a reservation waits for the old client to close and a new one to open.</summary>
    internal int TimeoutMs = 10 * 60 * 1000;
    /// <summary>Asks the client to close (WM_CLOSE); tests replace it to simulate a client that ignores it.</summary>
    internal Func<nint, bool> CloseClient = static window => Native.PostMessage(window, Native.WmClose, 0, 0);
    internal int? Account => restart?.Account;
    /// <summary>True once the old client has exited and the reservation waits for the next WoW client.</summary>
    internal bool AwaitingClient => restart is { ExitedAt: not null };
    internal string? Status => restart switch
    {
        null => null,
        { ExitedAt: null } r => $"Account {r.Account}: closing WoW (PID {r.Old.Pid})…",
        var r => $"Account {r.Account}: start WoW and log in — the next WoW client that opens takes account {r.Account}'s place",
    };

    internal void RequireNone(string action)
    {
        if (restart is { } r) throw new InvalidOperationException($"Account {r.Account} is restarting. Wait for its new WoW window, or click Cancel restart, before {action}.");
    }
    /// <summary>
    /// Closes one client and reserves its account for the next WoW client the user starts.
    /// Only that client is touched: no layout pass, and the main account is unchanged.
    /// Throws without changing anything when the process cannot be opened and verified.
    /// </summary>
    internal void Begin(int account, ManagedWindow? expected = null)
    {
        RequireNone("restarting another client");
        if (owner.Editing) throw new InvalidOperationException("Close Settings before restarting a client.");
        if (account < 1 || account > owner.Settings.Current.Slots.Count || !owner.Accounts.TryGetValue(account, out var window) || !window.Valid)
            throw new InvalidOperationException("That slot has no running WoW window.");
        // The confirmation names one client; a nested message loop may have changed the slot since.
        if (expected != null && !ReferenceEquals(window, expected))
            throw new InvalidOperationException($"Account {account} changed while you were confirming. Nothing was closed; check the slot and try again.");
        // No terminate right here: a client that cannot be force-ended can still close normally.
        var process = Native.OpenProcess(Native.Synchronize | Native.ProcessQueryLimitedInformation, false, window.Pid);
        if (process == 0) throw new InvalidOperationException($"Could not open WoW process {window.Pid}. If WoW runs as administrator, run this app at the same level.");
        if (!Native.GetProcessTimes(process, out var created, out _, out _, out _) || DateTime.FromFileTimeUtc(created).Ticks != window.StartTicks)
        {
            Native.CloseHandle(process);
            throw new InvalidOperationException("That WoW process has changed. Click Refresh and try again.");
        }
        owner.Swaps.Cancel($"restart of account {account}");
        owner.Accounts.Remove(account);
        restart = new PendingRestart(account, window, process, DateTime.UtcNow.Ticks, Environment.TickCount64);
        if (!CloseClient(window.Handle))
        {
            restart = null;
            Native.CloseHandle(process);
            owner.Accounts[account] = window;
            owner.Publish();
            throw new InvalidOperationException($"Could not ask WoW (PID {window.Pid}) to close.");
        }
        Program.LogLine($"Restart of account {account}: asked PID {window.Pid} (HWND {window.Handle}) to close; main {owner.MainAccount}. The next WoW client that opens takes this account.");
        owner.Publish();
        owner.Changed?.Invoke();
    }
    /// <summary>Notices the old client's exit and ends a reservation that waited too long.</summary>
    internal void Refresh()
    {
        if (restart is not { } r) return;
        if (r.ExitedAt == null && Native.WaitForSingleObject(r.Process, 0) == Native.WaitObject0)
        {
            r.ExitedAt = Environment.TickCount64;
            Program.LogLine($"Restart of account {r.Account}: PID {r.Old.Pid} exited after {r.ExitedAt - r.ClosedAt} ms. Waiting for a new WoW client.");
            owner.Changed?.Invoke();
        }
        if (Environment.TickCount64 - r.ClosedAt >= TimeoutMs) End($"expired after {TimeoutMs / 60000.0:0.#} min");
    }
    /// <summary>
    /// Once per restart: the PID whose client has ignored the close request for
    /// <see cref="ForceAfterMs"/>, so the UI can ask whether to end it. Null otherwise.
    /// </summary>
    internal int? ForceEndDue()
    {
        Refresh();
        if (restart is not { ExitedAt: null, ForceOffered: false } r || Environment.TickCount64 - r.ClosedAt < ForceAfterMs) return null;
        r.ForceOffered = true;
        return r.Old.Pid;
    }
    /// <summary>
    /// Ends the old client. The reservation's open handle keeps its PID from being reused, so
    /// the PID still names that process; its creation time is checked again anyway.
    /// </summary>
    internal void ForceEnd()
    {
        if (restart is not { ExitedAt: null } r || Native.WaitForSingleObject(r.Process, 0) == Native.WaitObject0) return;
        var process = Native.OpenProcess(Native.ProcessTerminate | Native.ProcessQueryLimitedInformation, false, r.Old.Pid);
        if (process == 0) throw new InvalidOperationException($"Could not end WoW (PID {r.Old.Pid}). If WoW runs as administrator, run this app at the same level, or close it yourself.");
        try
        {
            if (!Native.GetProcessTimes(process, out var created, out _, out _, out _) || DateTime.FromFileTimeUtc(created).Ticks != r.Old.StartTicks
                || !Native.TerminateProcess(process, 1))
                throw new InvalidOperationException($"Could not end WoW (PID {r.Old.Pid}).");
        }
        finally { Native.CloseHandle(process); }
        Program.LogLine($"Restart of account {r.Account}: ended PID {r.Old.Pid} at the user's request.");
    }
    internal void Cancel() => End("cancelled");
    /// <summary>
    /// Drops the reservation. A still-running old client gets its exact account back, with no
    /// layout pass; once it has exited the slot stays empty for normal discovery or Catch.
    /// </summary>
    internal void End(string reason)
    {
        if (restart is not { } r) return;
        restart = null;
        var exited = r.ExitedAt != null || Native.WaitForSingleObject(r.Process, 0) == Native.WaitObject0;
        Native.CloseHandle(r.Process);
        var restored = !exited && r.Old.Valid && !owner.Accounts.ContainsKey(r.Account);
        if (restored) owner.Accounts[r.Account] = r.Old;
        Program.LogLine($"Restart of account {r.Account} ended: {reason}; {(restored ? $"PID {r.Old.Pid} kept in its slot" : "slot left empty")}.");
        owner.SetStatus(restored ? $"Restart of account {r.Account} {reason}; PID {r.Old.Pid} stays in its slot"
            : $"Restart of account {r.Account} {reason}; account {r.Account} is empty — start WoW, then use Catch / assign if it is not picked up");
        owner.Publish();
        owner.Changed?.Invoke();
    }
    /// <summary>Rescan: true for the client being restarted, which stays out of every slot until it exits or the restart is cancelled.</summary>
    internal bool Holds(ManagedWindow window) => restart is { } r && window.Pid == r.Old.Pid && window.StartTicks == r.Old.StartTicks;
    /// <summary>
    /// Rescan: clients started after the restart began are held for it, earliest first, and taken
    /// out of <paramref name="unassigned"/>; once the old client has exited the first of them takes
    /// the account. Earlier windows keep the normal rules but never the reserved account number.
    /// </summary>
    internal void TakeFresh(List<ManagedWindow> unassigned)
    {
        if (restart is not { } reserved) return;
        var fresh = unassigned.Where(w => w.StartTicks > reserved.Since).ToList();
        unassigned.RemoveAll(fresh.Contains);
        if (reserved.ExitedAt != null && fresh.Count > 0) Adopt(reserved, fresh[0]);
    }
    private void Adopt(PendingRestart r, ManagedWindow window)
    {
        restart = null;
        Native.CloseHandle(r.Process);
        owner.Accounts[r.Account] = window;
        Program.LogLine($"Restart of account {r.Account}: took PID {window.Pid} (HWND {window.Handle}, \"{window.Title}\"), the first WoW client opened since the restart, after {Environment.TickCount64 - r.ClosedAt} ms. Placing only this window.");
        owner.PlaceAccount(r.Account, window);
        owner.SetStatus(owner.LayoutStatus());
        owner.Publish();
        owner.Changed?.Invoke();
    }
}
