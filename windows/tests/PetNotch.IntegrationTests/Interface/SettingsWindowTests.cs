using System.Windows;
using System.Windows.Interop;
using PetNotch.Core.Localization;
using PetNotch.Core.Settings;
using PetNotch.Infrastructure.Settings;
using PetNotch.UI.Controls;
using PetNotch.UI.Settings;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.Tests;

[Collection(nameof(WpfHost))]
public sealed class SettingsWindowTests(WpfHost host)
{
    private static readonly string[] Pages = ["General", "Appearance", "Modules", "Pets", "Productivity", "Performance", "About"];

    public static TheoryData<string, string> PagesAndLanguages => [.. Pages.SelectMany(page => LocalizationService.Languages.Select(language => (page, language)))];

    [Theory, MemberData(nameof(PagesAndLanguages))]
    public void Every_page_is_readable_in_every_language(string page, string language) => host.Run(scene =>
    {
        scene.Fill();
        scene.Settings.Update(s => s with { General = s.General with { Language = language } });
        foreach (var row in RowsOf(scene.OpenSettings(page)))
        {
            if (row is ModuleRow module) module.IsExpanded = true;
            if (row is NoticesRow notices) notices.IsExpanded = true;
        }
        scene.Settle();
        scene.SettingsWindow!.AssertIsReadable();
        scene.Preferences.Set(scene.Preferences.Current with { TextScale = 2.25 });
        scene.Settle();
        scene.SettingsWindow!.AssertIsWhole();
    });

    [Fact]
    public void Icons_are_as_large_as_their_place_says() => host.Run(scene =>
    {
        scene.OpenSettings("Modules");
        Assert.Equal([11, 16, 18], scene.SettingsWindow!.Find<Icon>().Select(icon => icon.FontSize).Distinct().Order());
    });

    [Fact]
    public void Every_row_keeps_what_the_user_chooses() => host.Run(scene =>
    {
        scene.Fill();
        foreach (var page in Pages)
        {
            foreach (var row in RowsOf(scene.OpenSettings(page))) TryEverything(row);
        }
        scene.Wait(1);
        Assert.Equal(scene.Settings.Current, scene.Get<SettingsFile>().Load());
    });

    [Fact]
    public void Another_language_is_used_at_once() => host.Run(scene =>
    {
        scene.OpenSettings("General");
        scene.Settings.Update(s => s with { General = s.General with { Language = "es" } });
        scene.Settle();
        Assert.Contains("Mostrar la isla", scene.SettingsWindow!.Texts());
        Assert.Equal("General", ((SettingsViewModel)scene.SettingsWindow!.DataContext).Selected!.Id);
    });

    [Fact]
    public void It_exists_only_while_it_is_open() => host.Run(scene =>
    {
        scene.OpenSettings("Performance");
        var first = scene.SettingsWindow!;
        scene.OpenSettings("About");
        Assert.Same(first, scene.SettingsWindow);
        Assert.Equal(2, scene.Windows.Activated.Count);

        scene.OpenSettings("Performance");
        first.Close();
        var readings = scene.Process.Readings;
        scene.Wait(5);
        Assert.Equal(readings, scene.Process.Readings);
        scene.OpenSettings("General");
        Assert.NotSame(first, scene.SettingsWindow);
    });

    [Fact]
    public void Nothing_is_measured_while_it_is_minimized() => host.Run(scene =>
    {
        const uint SizeChanged = 0x0005;
        scene.OpenSettings("Performance");
        var window = new WindowInteropHelper(scene.SettingsWindow!).Handle;
        var readings = scene.Process.Readings;
        scene.Wait(5);
        Assert.True(scene.Process.Readings > readings);

        Native.SendMessage(window, SizeChanged, 1, 0);
        readings = scene.Process.Readings;
        scene.Wait(5);
        Assert.Equal((WindowState.Minimized, readings), (scene.SettingsWindow!.WindowState, scene.Process.Readings));

        Native.SendMessage(window, SizeChanged, 0, 0);
        scene.Wait(5);
        Assert.True(scene.Process.Readings > readings);
    });

    [Fact]
    public void Everything_goes_back_to_the_start_only_after_asking() => host.Run(scene =>
    {
        scene.Settings.Update(s => s with { Appearance = s.Appearance with { Width = 200 } });
        scene.OpenSettings("General");
        scene.SettingsWindow!.Use("Restore");
        scene.Settle();
        Assert.Equal(200, scene.Settings.Current.Appearance.Width);
        scene.SettingsWindow!.Use("Yes, restore everything");
        scene.Settle();
        Assert.Equal(new AppearanceSettings().Width, scene.Settings.Current.Appearance.Width);
    });

    private static IEnumerable<SettingsRow> RowsOf(SettingsPage page) => page.Groups.SelectMany(group => group.Rows);

    private static void TryEverything(SettingsRow row)
    {
        switch (row)
        {
            case ModuleRow module:
                AssertSwitches(() => module.IsOn, value => module.IsOn = value);
                foreach (var option in module.Options) TryEverything(option);
                break;
            case SwitchRow item:
                AssertSwitches(() => item.IsOn, value => item.IsOn = value);
                break;
            case ChoiceRow choice:
                var chosen = choice.Selected;
                Assert.NotNull(chosen);
                Assert.All(choice.Options, option =>
                {
                    choice.Selected = option;
                    Assert.Equal(option, choice.Selected);
                });
                choice.Selected = chosen;
                break;
            case SliderRow slider:
                var value = slider.Value;
                Assert.All([slider.Limits.Minimum, slider.Limits.Maximum, value], point =>
                {
                    slider.Value = point;
                    Assert.Equal(point, slider.Value, slider.Limits.Step / 2);
                    Assert.NotEmpty(slider.Text);
                });
                break;
        }
    }

    private static void AssertSwitches(Func<bool> read, Action<bool> write)
    {
        var before = read();
        write(!before);
        Assert.Equal(!before, read());
        write(before);
        Assert.Equal(before, read());
    }
}
