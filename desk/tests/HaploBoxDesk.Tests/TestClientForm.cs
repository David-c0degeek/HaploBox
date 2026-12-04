namespace HaploBoxDesk;

/// <summary>The mock WoW client the self-test starts (test exe --test-client N): counts position and style changes.</summary>
internal sealed class TestClientForm : Form
{
    internal const uint CounterMessage = 0x8141;
    private int positionChanges, styleChanges;
    protected override void WndProc(ref Message message)
    {
        if ((uint)message.Msg == CounterMessage)
        {
            if ((int)message.WParam == 2) { positionChanges = styleChanges = 0; message.Result = 0; }
            else message.Result = (int)message.WParam == 0 ? positionChanges : styleChanges;
            return;
        }
        if ((uint)message.Msg == TestNative.WmWindowPosChanged) positionChanges++;
        if ((uint)message.Msg == TestNative.WmStyleChanged) styleChanges++;
        base.WndProc(ref message);
    }
}
