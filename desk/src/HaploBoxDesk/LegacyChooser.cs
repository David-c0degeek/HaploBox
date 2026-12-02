namespace HaploBoxDesk;

/// <summary>Asks the owner which old WoWWindowKit settings to use on Desk's first start.</summary>
internal static class LegacyChooser
{
    /// <summary>The owner's answer; closing the question is Cancel (Desk then exits without writing anything).</summary>
    internal static LegacyApp.Choice Ask(IReadOnlyList<string> found)
    {
        while (true)
        {
            var page = new TaskDialogPage
            {
                Caption = AppSettings.DefaultDisplayName,
                Heading = found.Count == 0 ? "No old WoWWindowKit settings found" : "Which WoWWindowKit settings should HaploBox Desk use?",
                Text = found.Count == 0
                    ? "No WoWWindowKit shortcut pointed to a folder with valid settings. Choose the old app's folder, or start with the default layouts."
                    : "Several old WoWWindowKit folders have settings. Pick one, choose another folder, or start with the default layouts. The old files are not changed.",
                AllowCancel = true,
            };
            foreach (var folder in found) page.RadioButtons.Add(new TaskDialogRadioButton(folder) { Tag = folder });
            if (page.RadioButtons.Count > 0) page.RadioButtons[0].Checked = true;
            var use = new TaskDialogButton("Use selected");
            var browse = new TaskDialogButton("Choose folder…");
            var fresh = new TaskDialogButton("Start fresh");
            if (found.Count > 0) page.Buttons.Add(use);
            page.Buttons.Add(browse);
            page.Buttons.Add(fresh);
            var answer = TaskDialog.ShowDialog(page);
            if (answer == use && page.RadioButtons.FirstOrDefault(b => b.Checked)?.Tag is string selected) return LegacyApp.Choice.Use(selected);
            if (answer == fresh) return LegacyApp.Choice.StartFresh;
            if (answer != browse) return LegacyApp.Choice.Cancel;
            using var picker = new FolderBrowserDialog { Description = "The folder that holds WoWWindowKit.exe and its settings.json", UseDescriptionForTitle = true };
            if (picker.ShowDialog() != DialogResult.OK) continue;
            if (LegacyApp.IsValidInstall(picker.SelectedPath)) return LegacyApp.Choice.Use(picker.SelectedPath);
            DarkTheme.Message(null, "That folder has no valid settings.json from WoWWindowKit.", AppSettings.DefaultDisplayName);
        }
    }
}
