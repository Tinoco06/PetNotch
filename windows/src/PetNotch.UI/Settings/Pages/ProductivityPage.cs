using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Settings;
using PetNotch.Core.Threading;
using PetNotch.Modules.Reminders;
using PetNotch.UI.Settings.Rows;

namespace PetNotch.UI.Settings.Pages;

public sealed class ProductivityPage : SettingsPage
{
    private readonly ReminderList _reminders;
    private readonly FocusMode _focus;

    public ProductivityPage(ReminderList reminders, FocusMode focus, ISettingsService settings, TimeProvider time, ILocalizationService text)
        : base("Productivity", IconKind.Focus, settings, text)
    {
        (_reminders, _focus) = (reminders, focus);
        var work = Section(s => s.Productivity, (s, value) => s with { Productivity = value });
        Groups =
        [
            new(null, new SwitchRow(text["FocusMode"], text["FocusMode.Description"], () => focus.Value, value => focus.Value = value)),
            new(text["Module.Reminders"],
                new RemindersRow(reminders, settings, time, text),
                work.Switch("Productivity.Sound", p => p.PlaysSound, (p, value) => p with { PlaysSound = value }),
                work.Switch("Productivity.Notify", p => p.NotifiesWhenHidden, (p, value) => p with { NotifiesWhenHidden = value })),
            new(text["Timer.Pomodoro"],
                work.Slider("Productivity.Focus", () => new(1, 180), p => p.FocusMinutes, (p, value) => p with { FocusMinutes = (int)value }, Minutes),
                work.Slider("Productivity.ShortBreak", () => new(1, 60), p => p.ShortBreakMinutes, (p, value) => p with { ShortBreakMinutes = (int)value }, Minutes),
                work.Slider("Productivity.LongBreak", () => new(1, 120), p => p.LongBreakMinutes, (p, value) => p with { LongBreakMinutes = (int)value }, Minutes),
                work.Slider("Productivity.Rounds", () => new(2, 8), p => p.RoundsBeforeLongBreak, (p, value) => p with { RoundsBeforeLongBreak = (int)value }, Number),
                work.Switch("Productivity.Automatic", p => p.StartsNextPhaseAutomatically, (p, value) => p with { StartsNextPhaseAutomatically = value }),
                work.Switch("Productivity.FocusMode", p => p.FocusModeWhileWorking, (p, value) => p with { FocusModeWhileWorking = value })),
        ];
    }

    protected override void Follow(DisposableBag subscriptions)
    {
        subscriptions.Add(_reminders.Subscribe(_ => Refresh()));
        subscriptions.Add(_focus.Subscribe(_ => Refresh()));
    }
}
