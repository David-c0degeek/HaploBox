namespace HaploBoxDesk;

/// <summary>
/// Where each account's window lives when windows are placed by role: the leader in the main slot,
/// the first toon whose saved role is healer (and who is not the leader) in the owner's healer slot,
/// everyone else in account order (F2, F3, …) in the remaining slots. A toon without a known role is never taken
/// for a healer; with no known healer the healer slot is filled in account order. The healer slot is
/// one setting for every layout; a layout with fewer slots gives a reason. Only a verified team with
/// every slot's toon set gives a plan; otherwise the reason, and nothing may move.
/// </summary>
internal static class RolePlan
{
    internal static (IReadOnlyDictionary<int, int>? Homes, string? Reason) Compute(TeamSnapshot? team, IReadOnlyDictionary<int, string> toons, int slotCount, int healerSlot)
    {
        if (team == null) return (null, "the team is not confirmed");
        var keys = team.Order.Select(TeamSnapshot.Key).ToList();
        if (keys.Distinct().Count() != keys.Count) return (null, "the team lists a toon twice");
        if (team.Leader is not { } leader || !team.Has(leader)) return (null, "the leader is not in the team");
        if (team.Order.Count != slotCount) return (null, $"the team has {team.Order.Count} toons and the layout {slotCount} slots");
        if (healerSlot < 2 || healerSlot > slotCount) return (null, $"the healer slot must be 2–{slotCount}");
        var accountOf = new Dictionary<string, int>();
        for (var account = 1; account <= slotCount; account++)
        {
            if (!toons.TryGetValue(account, out var name)) return (null, $"account {account} has no toon set");
            if (!team.Has(name)) return (null, $"{name} (account {account}) is not in the team");
            if (!accountOf.TryAdd(TeamSnapshot.Key(name), account)) return (null, $"{name} is set on two accounts");
        }
        var homes = new Dictionary<int, int> { [accountOf[TeamSnapshot.Key(leader)]] = 1 };
        if (team.Order.FirstOrDefault(n => team.RoleOf(n) == "healer" && !team.IsLeader(n)) is { } healer)
            homes[accountOf[TeamSnapshot.Key(healer)]] = healerSlot;
        // The others keep the order of their account keys (F2, F3, …), not the team list's order.
        using var free = Enumerable.Range(2, slotCount - 1).Where(s => !homes.ContainsValue(s)).ToList().GetEnumerator();
        for (var account = 1; account <= slotCount; account++)
        {
            if (homes.ContainsKey(account)) continue;
            free.MoveNext();
            homes[account] = free.Current;
        }
        return (homes, null);
    }

    /// <summary>The own slots these settings ask for: null for account slots. Throws, before anything moves, when by role has no plan.</summary>
    internal static IReadOnlyDictionary<int, int>? For(AppSettings settings, TeamView view)
    {
        if (!settings.PlaceByRole) return null;
        var (homes, reason) = Plan(settings, view);
        return homes ?? throw new InvalidOperationException($"Placing windows by role is waiting: {reason}. Nothing was moved; fix that first, or turn off Place windows by role.");
    }

    /// <summary>Compute for these settings; when the team is not confirmed the reason says what Desk sees.</summary>
    internal static (IReadOnlyDictionary<int, int>? Homes, string? Reason) Plan(AppSettings settings, TeamView view)
    {
        var (homes, reason) = Compute(view.Verified, settings.AccountToons, settings.Current.Slots.Count, settings.HealerSlot);
        return (homes, view.Verified == null ? $"{reason} ({view.Describe()})" : reason);
    }

    internal static bool Same(IReadOnlyDictionary<int, int>? a, IReadOnlyDictionary<int, int>? b) =>
        a == null || b == null ? a == b : a.Count == b.Count && a.All(p => b.TryGetValue(p.Key, out var v) && v == p.Value);
}
