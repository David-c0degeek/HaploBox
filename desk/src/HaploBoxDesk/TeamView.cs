namespace HaploBoxDesk;

/// <summary>
/// What Desk knows about the team. Only Verified may ever place windows: it needs every account's
/// file read now and agreeing, or the account the owner chose read now.
/// </summary>
internal sealed record TeamView(TeamState State, TeamSnapshot? Team, string? From, IReadOnlyList<string> Disputing, IReadOnlyList<string> Problems)
{
    internal static readonly TeamView Nothing = new(TeamState.None, null, null, [], []);
    internal TeamSnapshot? Verified => State is TeamState.Agreed or TeamState.Chosen ? Team : null;
    internal string Describe() => State switch
    {
        TeamState.Agreed => $"Team: {Team!.Order.Count} toons, leader {Team.Leader ?? "not set"} (every account agrees)",
        TeamState.Chosen => $"Team from {From} (your choice): {Team!.Order.Count} toons, leader {Team.Leader ?? "not set"}",
        TeamState.Disputed => $"Team from {From} (newest save) disagrees with {string.Join(", ", Disputing)}: /reload every toon, or choose an account",
        TeamState.Unconfirmed => $"Team {(Team == null ? "unknown" : "from " + From)}, not confirmed: {string.Join("; ", Problems)}",
        _ => Problems.Count > 0 ? "No HaploBox team: " + string.Join("; ", Problems) : "No HaploBox team found yet",
    };
}
