namespace HaploBoxDesk;

/// <summary>A Lua table as WoW saves it: keys are strings or numbers.</summary>
internal sealed class LuaTable
{
    internal Dictionary<object, object?> Entries { get; } = [];
    internal object? this[string key] => Entries.TryGetValue(key, out var value) ? value : null;
    /// <summary>The values at 1, 2, 3… up to the first gap.</summary>
    internal IEnumerable<object?> List()
    {
        for (var i = 1; Entries.TryGetValue((double)i, out var value); i++) yield return value;
    }
}
