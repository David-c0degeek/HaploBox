namespace HaploBoxDesk;

/// <summary>
/// Desk's test exe: <c>HaploBoxDesk.Tests.exe [group,group…]</c> runs the self-test (all groups
/// without an argument); <c>--test-client N</c> is one mock WoW client the self-test starts.
/// </summary>
internal static class TestProgram
{
    [STAThread]
    private static int Main(string[] args)
    {
        Program.ConfigureApplication();
        if (args.Contains("--test-client"))
        {
            var number = int.Parse(Program.Option(args, "--test-client")!, System.Globalization.CultureInfo.InvariantCulture);
            using var client = new TestClientForm { Text = $"WoW {number}", StartPosition = FormStartPosition.Manual, Bounds = new Rectangle(80 + number * 8, 80 + number * 8, 280, 180) };
            Application.Run(client);
            return 0;
        }
        return SelfTest.Run(args.FirstOrDefault());
    }
}
