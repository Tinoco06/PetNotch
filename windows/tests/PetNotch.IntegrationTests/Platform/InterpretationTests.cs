using Microsoft.Extensions.Logging.Abstractions;
using PetNotch.Core.Display;
using PetNotch.Core.Platform;
using PetNotch.Platform.Windows.Display;
using PetNotch.Platform.Windows.Performance;
using PetNotch.Platform.Windows.Power;
using PetNotch.Platform.Windows.Shell;

namespace PetNotch.Tests;

/// <summary>What is understood from the answers of Windows, including those of computers that are not at hand.</summary>
public sealed class InterpretationTests
{
    private const byte NoBattery = 128, Charging = 8, Unknown = 255;
    private const uint UnknownTime = uint.MaxValue;

    [Fact]
    public void Power_of_a_desktop_and_of_a_laptop()
    {
        static PowerState Read(byte line, byte flag, byte percent, uint seconds = UnknownTime, byte saver = 0) => PowerService.Interpret(new()
        {
            ACLineStatus = line, BatteryFlag = flag, BatteryLifePercent = percent, BatteryLifeTime = seconds, SystemStatusFlag = saver,
        });

        Assert.Equal(PowerState.Desktop, Read(line: 1, NoBattery, Unknown));
        Assert.Equal(new(true, 57, true, true, false, null), Read(line: 1, Charging, 57));
        Assert.Equal(new(true, 57, false, false, true, TimeSpan.FromHours(2)), Read(line: 0, 0, 57, 7200, saver: 1));
        Assert.Equal(new(true, 9, false, false, false, null), Read(line: 0, 2, 9));
        // A battery that has just been connected, and a computer that does not know if it has one.
        Assert.Null(Read(line: 1, 0, Unknown).Percent);
        Assert.False(Read(line: Unknown, Unknown, Unknown).HasBattery);
    }

    [Fact]
    public void Full_screen_is_covering_the_monitor_without_being_a_normal_window()
    {
        var monitor = new PixelRect(1920, 0, 2560, 1440);
        Assert.True(FullscreenDetector.Covers(monitor, monitor, isMaximizedWindow: false));
        Assert.True(FullscreenDetector.Covers(new(1919, -1, 2562, 1442), monitor, isMaximizedWindow: false));
        Assert.False(FullscreenDetector.Covers(new(1912, -8, 2576, 1456), monitor, isMaximizedWindow: true));
        Assert.False(FullscreenDetector.Covers(new(1920, 0, 2560, 1400), monitor, isMaximizedWindow: false));
    }

    [Fact]
    public void The_graphics_card_is_as_busy_as_its_busiest_engine()
    {
        Assert.Equal(0.5, SystemCounters.BusiestEngine(
        [
            ("pid_4_luid_0x0_0xA_phys_0_eng_0_engtype_3D", 30), ("pid_8_luid_0x0_0xA_phys_0_eng_0_engtype_3D", 20),
            ("pid_4_luid_0x0_0xA_phys_0_eng_1_engtype_Copy", 40), ("strange name", 1),
        ]));
        Assert.Equal(1, SystemCounters.BusiestEngine([("pid_1_luid_a", 90), ("pid_2_luid_a", 90)]));
        Assert.Null(SystemCounters.BusiestEngine([]));
    }

    [Fact]
    public void Disks_are_measured_one_by_one()
    {
        Assert.Equal(0.75, SystemCounters.BusiestDisk([("0 C:", 90), ("1 D:", 25), ("_Total", 5)]));
        Assert.Equal(0, SystemCounters.BusiestDisk([("0 C:", 104)]));
        Assert.Null(SystemCounters.BusiestDisk([("_Total", 50)]));
    }

    [Theory]
    [InlineData(@"C:\Windows\explorer.exe", true)]
    [InlineData(@"c:\windows\EXPLORER.EXE", true)]
    [InlineData(@"C:\Windows\does-not-exist.exe", false)]
    [InlineData(@"C:\Windows\win.ini", false)]
    [InlineData(@"C:\Windows\explorer.exe /select,C:\", false)]
    [InlineData(@"explorer.exe", false)]
    [InlineData(@"\Windows\explorer.exe", false)]
    [InlineData(@"\\localhost\C$\Windows\explorer.exe", false)]
    [InlineData(@"\\?\C:\Windows\explorer.exe", false)]
    [InlineData(@"https://example.com/program.exe", false)]
    [InlineData(@"C:/Windows/explorer.exe", false)]
    [InlineData("", false)]
    public void Only_programs_of_this_computer_can_be_opened(string path, bool expected) =>
        Assert.Equal(expected, new Launcher(NullLogger<Launcher>.Instance).CanOpen(path));
}
