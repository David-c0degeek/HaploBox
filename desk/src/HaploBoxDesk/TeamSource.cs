namespace HaploBoxDesk;

/// <summary>
/// Reads HaploBoxTeam from every account's SavedVariables\HaploBox.lua under WTF\Account. A file is
/// read again only when its length or write time changes; a failed read is retried on the next refresh
/// and the last good team is kept for display only. Read-only: Desk never writes these files.
/// </summary>
internal sealed class TeamSource
{
    internal const string FileName = "HaploBox.lua";
    private sealed class Account
    {
        internal TeamSnapshot? Good;
        internal DateTime GoodWrite;
        internal (long Length, DateTime Write)? Key;
        internal string? Problem;
        internal bool HadFile;
        /// <summary>The file once held a team, so losing it is a problem, not "no opinion".</summary>
        internal bool HadTeam;
    }
    private readonly Dictionary<string, Account> accounts = new(StringComparer.OrdinalIgnoreCase);
    private string? root;
    /// <summary>Gets one short line per new problem: the account folder name and a reason, never contents or paths.</summary>
    internal Action<string>? Log;
    internal TeamView View { get; private set; } = TeamView.Nothing;
    internal IReadOnlyList<string> AccountNames => accounts.Where(a => a.Value.HadFile).Select(a => a.Key).Order(StringComparer.OrdinalIgnoreCase).ToList();

    /// <summary>The WTF\Account folder next to a WoW executable.</summary>
    internal static string AccountRoot(string exePath) => Path.Combine(Path.GetDirectoryName(exePath)!, "WTF", "Account");

    internal TeamView Refresh(string? accountRoot, string? chosen)
    {
        if (!string.Equals(accountRoot, root, StringComparison.OrdinalIgnoreCase)) { accounts.Clear(); root = accountRoot; }
        // Anything that stops a full pass leaves no verified team behind.
        View = TeamView.Nothing;
        if (root == null || !Directory.Exists(root))
            return View = TeamView.Nothing with { Problems = [root == null ? "no WoW client seen yet" : "the WoW account folder is missing"] };
        try
        {
            var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var folder in Directory.EnumerateDirectories(root))
            {
                var name = Path.GetFileName(folder);
                if (string.Equals(name, "SavedVariables", StringComparison.OrdinalIgnoreCase)) continue;
                seen.Add(name);
                if (!accounts.TryGetValue(name, out var account)) accounts[name] = account = new Account();
                Read(name, account, Path.Combine(folder, "SavedVariables", FileName));
            }
            foreach (var (name, account) in accounts.Where(a => !seen.Contains(a.Key) && a.Value.HadFile)) SetProblem(name, account, "account folder missing");
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or System.Security.SecurityException or ArgumentException or NotSupportedException)
        {
            return View = TeamView.Nothing with { Problems = ["the WoW account folder cannot be read (" + ex.GetType().Name + ")"] };
        }
        return View = Decide(chosen);
    }

    private void Read(string name, Account account, string path)
    {
        try
        {
            var file = new FileInfo(path);
            if (!file.Exists)
            {
                if (account.HadFile) { account.Good = null; account.Key = null; SetProblem(name, account, "HaploBox file missing"); }
                return;
            }
            account.HadFile = true;
            var key = (file.Length, file.LastWriteTimeUtc);
            if (account.Key == key && account.Problem == null) return;
            account.Key = null; // set again only after a good read
            var team = TeamSnapshot.From(SavedVariablesReader.Parse(SavedVariablesReader.ReadFile(path)));
            if (team == null)
            {
                // A file that once held a team and now has none keeps its last team for display only.
                if (account.HadTeam) { SetProblem(name, account, "the team is missing from the file"); return; }
                account.Good = null; account.Key = key; account.Problem = null;
                return;
            }
            account.Good = team; account.HadTeam = true; account.GoodWrite = file.LastWriteTimeUtc; account.Key = key; account.Problem = null;
        }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException or InvalidDataException or System.Security.SecurityException or ArgumentException or NotSupportedException)
        {
            account.Key = null;
            SetProblem(name, account, "unreadable (" + (ex is InvalidDataException ? ex.Message : ex.GetType().Name) + ")");
        }
    }

    private void SetProblem(string name, Account account, string problem)
    {
        if (account.Problem != problem) Log?.Invoke($"{name}: {problem}");
        account.Problem = problem;
    }

    private TeamView Decide(string? chosen)
    {
        var known = accounts.Where(a => a.Value.HadFile).ToList();
        var problems = known.Where(a => a.Value.Problem != null)
            .Select(a => $"{a.Key} {a.Value.Problem}{(a.Value.Good != null ? $", last good from {a.Value.GoodWrite.ToLocalTime():HH:mm}" : "")}").ToList();
        if (chosen != null)
        {
            if (accounts.TryGetValue(chosen, out var pick) && pick.HadFile && pick.Problem == null && pick.Good != null)
                return new TeamView(TeamState.Chosen, pick.Good, chosen, [], problems);
            return new TeamView(TeamState.Unconfirmed, null, chosen, [], [.. problems, $"your chosen account {chosen} has no readable team"]);
        }
        var current = known.Where(a => a.Value.Problem == null && a.Value.Good != null).OrderByDescending(a => a.Value.GoodWrite).ToList();
        if (current.Count == 0)
        {
            var cached = known.Where(a => a.Value.Good != null).OrderByDescending(a => a.Value.GoodWrite).FirstOrDefault();
            return cached.Value == null ? TeamView.Nothing with { Problems = problems }
                : new TeamView(TeamState.Unconfirmed, cached.Value.Good, cached.Key, [], problems);
        }
        var (from, newest) = (current[0].Key, current[0].Value.Good!);
        // Each account is checked against everything the accounts before it said, so two older accounts
        // with different roles for a toon the newest one has no role for still disagree.
        var merged = newest;
        var disputing = new List<string>();
        foreach (var (name, account) in current.Skip(1))
        {
            if (account.Good!.Agrees(merged)) merged = merged.With(account.Good);
            else disputing.Add(name);
        }
        if (disputing.Count > 0) return new TeamView(TeamState.Disputed, newest, from, disputing, problems);
        newest = merged;
        if (problems.Count > 0) return new TeamView(TeamState.Unconfirmed, newest, from, [], problems);
        return new TeamView(TeamState.Agreed, newest, from, [], []);
    }
}
