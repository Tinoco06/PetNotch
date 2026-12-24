using System.Runtime.InteropServices;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Platform.Windows.Interop;
using Windows.UI.ViewManagement;
using Windows.Win32;
using Windows.Win32.Graphics.Gdi;
using Windows.Win32.UI.Accessibility;
using Windows.Win32.UI.WindowsAndMessaging;

namespace PetNotch.Platform.Windows.Display;

/// <summary>Follows the personalization and accessibility pages of Windows settings.</summary>
public sealed class VisualPreferencesSource(MessageWindow window, IUiDispatcher ui)
    : StateSource<VisualPreferences>(ui, VisualPreferences.Default), IVisualPreferences
{
    private readonly UISettings _settings = new();

    protected override VisualPreferences Start()
    {
        window.Received += OnMessage;
        _settings.ColorValuesChanged += OnChanged;
        _settings.AdvancedEffectsEnabledChanged += OnChanged;
        _settings.TextScaleFactorChanged += OnChanged;
        return Read();
    }

    protected override void Stop()
    {
        window.Received -= OnMessage;
        _settings.ColorValuesChanged -= OnChanged;
        _settings.AdvancedEffectsEnabledChanged -= OnChanged;
        _settings.TextScaleFactorChanged -= OnChanged;
    }

    private void OnChanged(UISettings sender, object _) => Ui.Post(Refresh);

    /// <summary>Animations and contrast themes are announced to windows instead.</summary>
    private void OnMessage(WindowMessage message)
    {
        if (message.Id is PInvoke.WM_SETTINGCHANGE or PInvoke.WM_THEMECHANGED or PInvoke.WM_SYSCOLORCHANGE) Refresh();
    }

    private void Refresh()
    {
        if (IsActive) Publish(Read());
    }

    private VisualPreferences Read()
    {
        var background = ToRgb(_settings.GetColorValue(UIColorType.Background));
        return new(
            background.Luminance < 0.5, ToRgb(_settings.GetColorValue(UIColorType.Accent)), _settings.AnimationsEnabled,
            _settings.AdvancedEffectsEnabled, ReadContrast(), _settings.TextScaleFactor);
    }

    private static RgbColor ToRgb(global::Windows.UI.Color color) => new(color.R, color.G, color.B);

    private static ContrastTheme? ReadContrast()
    {
        static RgbColor Read(SYS_COLOR_INDEX index)
        {
            var color = PInvoke.GetSysColor(index);
            return new((byte)color, (byte)(color >> 8), (byte)(color >> 16));
        }

        return IsContrastOn()
            ? new(
                Read(SYS_COLOR_INDEX.COLOR_WINDOW), Read(SYS_COLOR_INDEX.COLOR_WINDOWTEXT), Read(SYS_COLOR_INDEX.COLOR_HIGHLIGHT),
                Read(SYS_COLOR_INDEX.COLOR_HIGHLIGHTTEXT), Read(SYS_COLOR_INDEX.COLOR_GRAYTEXT))
            : null;
    }

    private static unsafe bool IsContrastOn()
    {
        var contrast = new HIGHCONTRASTW { cbSize = (uint)Marshal.SizeOf<HIGHCONTRASTW>() };
        return PInvoke.SystemParametersInfo(SYSTEM_PARAMETERS_INFO_ACTION.SPI_GETHIGHCONTRAST, contrast.cbSize, &contrast, 0)
            && contrast.dwFlags.HasFlag(HIGHCONTRASTW_FLAGS.HCF_HIGHCONTRASTON);
    }
}
