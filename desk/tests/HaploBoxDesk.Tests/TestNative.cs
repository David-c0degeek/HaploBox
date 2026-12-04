using System.Runtime.InteropServices;

namespace HaploBoxDesk;

/// <summary>Windows calls and values only the self-test uses (SelfTest, SwapTests, TestClientForm).</summary>
internal static class TestNative
{
    internal const nint HwndTopMost = -1, HwndNoTopMost = -2;
    internal const uint WmWindowPosChanged = 0x47, WmStyleChanged = 0x7D;
    [DllImport("user32.dll")] internal static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] internal static extern nint SendMessage(nint window, uint message, nint wp, nint lp);
}
