namespace HaploBoxDesk;

/// <summary>The team as one account's HaploBox saved it: leader, member order and roles.</summary>
internal sealed record TeamSnapshot(string? Leader, IReadOnlyList<string> Order, IReadOnlyDictionary<string, string> Roles)
{
    internal static string Key(string name) => name.Trim().ToLowerInvariant();

    /// <summary>
    /// The HaploBoxTeam variable of a parsed file; null when the file has none, or only the table HaploBox
    /// makes at load before a team is set (no leader, no members, no roles). Any other team without a
    /// leader or members is an error, so it can never count as a team.
    /// </summary>
    internal static TeamSnapshot? From(Dictionary<string, object?> saved)
    {
        if (!saved.TryGetValue("HaploBoxTeam", out var value) || value is null) return null;
        if (value is not LuaTable team) throw new InvalidDataException("the team is not a table");
        static bool Unset(object? field) => field is null || field is LuaTable { Entries.Count: 0 };
        if (team["leader"] is null && Unset(team["order"]) && Unset(team["roles"])) return null;
        var order = (team["order"] as LuaTable)?.List().OfType<string>().Where(n => n.Trim().Length > 0).ToList() ?? [];
        var roles = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);
        if (team["roles"] is LuaTable r)
            foreach (var (name, role) in r.Entries)
                if (name is string n && role is string text) roles[n.Trim()] = text.Trim().ToLowerInvariant();
        var leader = (team["leader"] as string)?.Trim();
        if (string.IsNullOrEmpty(leader) || order.Count == 0) throw new InvalidDataException("the team has no leader or members");
        return new TeamSnapshot(leader, order, roles);
    }

    internal string? RoleOf(string name) => Roles.TryGetValue(name.Trim(), out var role) ? role : null;
    internal bool Has(string name) => Order.Any(n => Key(n) == Key(name));
    internal bool IsLeader(string name) => Leader is { } l && Key(l) == Key(name);

    /// <summary>
    /// Same leader and order, and no toon with two different roles, ignoring letter case and the order
    /// fields were saved in. A role one account has not learned yet is unknown there, not a conflict.
    /// </summary>
    internal bool Agrees(TeamSnapshot other) =>
        (Leader is null ? null : Key(Leader)) == (other.Leader is null ? null : Key(other.Leader))
        && Order.Select(Key).SequenceEqual(other.Order.Select(Key))
        && Roles.All(p => other.RoleOf(p.Key) is not { } role || role == p.Value);

    /// <summary>This team with the roles only the other one knows added (call only when they agree).</summary>
    internal TeamSnapshot With(TeamSnapshot other)
    {
        var roles = new Dictionary<string, string>(Roles, StringComparer.OrdinalIgnoreCase);
        foreach (var (name, role) in other.Roles) roles.TryAdd(name, role);
        return this with { Roles = roles };
    }
}
