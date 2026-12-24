# Modules

A module is one feature of the island: the volume, the timers, the music. This guide adds one from nothing. It tells which monitors are connected, and shows when one comes or goes. You need about sixty lines, and none of them is about windows, threads or animations.

Before starting, get the project running with [ONBOARDING.md](ONBOARDING.md). If you want to know why things are the way they are, read [ARCHITECTURE.md](ARCHITECTURE.md).

## What a module can do

A module is a class that derives from `ModuleBase`. It says what it is, watches something, and offers what it knows:

| It offers | Where it is seen | With |
| --- | --- | --- |
| A card | In the open panel, on the page it chooses | `Panel` |
| A small fact | When the pointer rests on the island | `Glance` |
| Something for the island at rest | Where the clock is | `Ambient` |
| News | On the island, for a few seconds | `Context.Show` |
| Something going on, like music | On the island, until it ends | `Context.Pin` and `Context.Remove` |

Everything is optional. A property that returns `null` has nothing to say, and the interface leaves no gap for it.

## An example, step by step

### 1. A name that never changes

Settings are saved under it. Add it to `src/PetNotch.Core/Modules/ModuleIds.cs`:

```csharp
public const string Monitors = "Monitors";
```

### 2. The module

Create `src/PetNotch.Modules/Monitors/MonitorsModule.cs`:

```csharp
using PetNotch.Core.Display;
using PetNotch.Core.Island;
using PetNotch.Core.Localization;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;

namespace PetNotch.Modules.Monitors;

public sealed class MonitorsModule(IDisplayService displays, ILocalizationService text) : ModuleBase(new(
    ModuleIds.Monitors, IconKind.Monitor, new(1, 0), IslandPriority.Medium, TimeSpan.FromSeconds(3), PanelPage.System, 20))
{
    public override object? Panel =>
        new StatusPanel(IconKind.Monitor, text.Format("Monitors.Count", displays.Current.Count), Names(displays.Current));

    protected override void OnStart() => WatchChanges(displays, (before, now) =>
    {
        Announce("Monitors.Connected", now, except: before);
        Announce("Monitors.Disconnected", before, except: now);
    });

    private void Announce(string title, EquatableList<DisplayInfo> monitors, EquatableList<DisplayInfo> except)
    {
        var different = monitors.ExceptBy(except.Select(monitor => monitor.Id), monitor => monitor.Id).ToArray();
        if (different.Length > 0) Context.Show("change", new CompactPresentation(IconKind.Monitor, text[title], Names(different)));
    }

    private static string Names(IEnumerable<DisplayInfo> monitors) => string.Join(", ", monitors.Select(monitor => monitor.Name));
}
```

What it says about itself, in order: its id, its icon, its version, which the log mentions if it fails, the priority of its news, how long they stay, the page of its card, and its place among the cards of that page. Priority and time are only the defaults: the user can change them, and turn the module off, in **Settings**, **Modules**. There is nothing to write for that.

It asks for what it needs in its constructor. Someone else creates it.

`"change"` is the key of the news. Showing the same key again replaces what is on the island instead of making a queue.

### 3. Say that it exists

One line in `AddModules`, in `src/PetNotch.App/Composition.cs`:

```csharp
.AddSingleton<IIslandModule, MonitorsModule>()
```

### 4. Its words

Add them to `src/PetNotch.Core/Localization/Strings.resx`, and their translation to `Strings.es.resx`. The first two are always needed: they are the name and the description of the module in the settings.

```xml
<data name="Module.Monitors" xml:space="preserve"><value>Monitors</value></data>
<data name="Module.Monitors.Description" xml:space="preserve"><value>A monitor that is connected or disconnected</value></data>
<data name="Monitors.Count" xml:space="preserve"><value>Monitors: {0}</value></data>
<data name="Monitors.Connected" xml:space="preserve"><value>Monitor connected</value></data>
<data name="Monitors.Disconnected" xml:space="preserve"><value>Monitor disconnected</value></data>
```

### 5. Its icon

Use one of `IconKind` if you can. For a new one, add a name to `IconKind`, in `src/PetNotch.Core/Modules/Presentation.cs`, and its character to `src/PetNotch.UI/Theming/IconGlyphs.cs`. It has to exist in both icon fonts of Windows: *Segoe Fluent Icons* and *Segoe MDL2 Assets*. A test checks it.

```csharp
[IconKind.Monitor] = '\uE7F4',
```

### 6. Its test

Create `tests/PetNotch.Modules.Tests/MonitorsModuleTests.cs`. `Run` starts the module as the program does, and gives you everything it asks to show. `KeyText` returns the keys, so tests do not depend on wording.

```csharp
using PetNotch.Core.Display;
using PetNotch.Core.Modules;
using PetNotch.Core.Platform;
using PetNotch.Core.Threading;
using PetNotch.Modules.Monitors;

namespace PetNotch.Tests;

public sealed class MonitorsModuleTests
{
    private static readonly DisplayInfo Laptop = new("1", "Laptop", default, default, 1.5, true), Desk = new("2", "Desk", default, default, 1, false);

    [Fact]
    public void Tells_which_monitor_comes_and_goes()
    {
        var displays = new FakeDisplays([Laptop]);
        using var module = new MonitorsModule(displays, new KeyText());
        var context = module.Run();
        Assert.Empty(context.Shown);

        displays.Set([Laptop, Desk]);
        Assert.Equal(("Monitors.Connected", "Desk"), (context.Last.Title, context.Last.Detail));
        Assert.Equal("Laptop, Desk", Assert.IsType<StatusPanel>(module.Panel).Detail);

        displays.Set([Laptop]);
        Assert.Equal(("Monitors.Disconnected", "Desk"), (context.Last.Title, context.Last.Detail));

        module.Stop();
        Assert.Equal(1, displays.Stops);
    }

    private sealed class FakeDisplays(EquatableList<DisplayInfo> monitors) : FakeSource<EquatableList<DisplayInfo>>(monitors), IDisplayService
    {
        public void Refresh() { }
    }
}
```

The last check matters as much as the others: a module that stops must stop listening to Windows.

Now `scripts\test.ps1` and `scripts\run.ps1`. That is all.

## Its life

| Moment | What happens | What you write |
| --- | --- | --- |
| Initialize | Once, the first time the user has it on. It receives its `Context` | Nothing |
| Start, Resume | Something is worth showing again | `OnStart` |
| Suspend, Stop | The session is locked, the computer sleeps, or the user turned it off | `OnStop`, and only if you took something yourself |
| Dispose | PetNotch closes | Nothing |

`ModuleBase` drops for you everything that you take through it. It also tells the interface to look at your card again after each of these:

| To | Use |
| --- | --- |
| React to the current value and to each new one | `Watch(source, value => …)` |
| React only to changes, with the value before | `WatchChanges(source, (before, now) => …)` |
| React to an event | `Listen(add, remove, handler)` |
| Do something later | `NewAlarm(time, ui, Update)` in the constructor, and then `_alarm.Set(delay)` |
| Release something of yours when it stops | `Own(disposable)` |

For a change that comes from none of them, such as a button of your card, call `NotifyChanged()`.

**If it fails.** Do not hide errors: let them out. PetNotch writes them down, turns off that module, and says so in the settings. The others go on, and turning it on again gives it another chance.

## Rules

- **No polling.** Listen to what changes. If Windows does not tell, measure only while your card is on the screen: `SetPanelVisible` tells you when. A timer of your own needs a reason, written beside it.
- **Do not announce how things already were.** People know that their monitor is connected. Only what changes is news, and that is why the example uses `WatchChanges`.
- **Do not make up data.** Without a value, return `null`, and the card disappears.
- **Do not reach for Windows or WPF.** `PetNotch.Modules` cannot see them, and does not compile if you try.
- **All the words come from the texts,** in both languages, and the numbers go through `text.Culture`.
- **Choose the priority with the user in mind:**

| Priority | For | Its news are seen in focus mode |
| --- | --- | --- |
| `Low` | What is there if you look: music | No |
| `Medium` | An answer to something the user did, or a small change | No |
| `High` | What the user asked to be told: a timer, a reminder | Yes |
| `Critical` | What costs something if it is missed: an empty battery | Yes |

An event of high priority can pass its own: `Context.Show(key, content, IslandPriority.High)`. This raises what the user chose, and never lowers it.

## A card of your own

`StatusPanel` is a fact with an icon, and shares its row with others like it. For more than that:

1. Write a class with what the card shows, for example `MonitorsPanel`. If it changes while it is on the screen, derive from `ObservableObject`. Buttons are commands of that class. [`VolumePanel`](../src/PetNotch.Modules/Volume/VolumePanel.cs) is a short one.
2. Return it from `Panel`.
3. Draw it in `src/PetNotch.UI/Island/Templates`, in the file of its page. The name of the template is the name of the class and the place where it is seen: `MonitorsPanel.Panel`.

```xml
<DataTemplate x:Key="MonitorsPanel.Panel">
  …
</DataTemplate>
```

The other places are `.Compact`, for what you `Pin`, and `.Preview`, for when the pointer rests on it. Implement `IHasProgress`, and the tide line fills as your activity advances.

Use the styles and brushes of the others (`Text.Strong`, `Text.Caption`, `Button.Icon`): they already know about dark mode, contrast themes and larger text. A button with only an icon needs a `ToolTip`, which is also what a screen reader says.

## Something new from Windows

If no service offers what you need:

1. Describe it in `src/PetNotch.Core/Platform`: an immutable record with the state, and an interface that is an `IStateSource` of it.

   ```csharp
   public sealed record LidState(bool IsOpen);

   public interface ILidService : IStateSource<LidState>;
   ```

2. Implement it in `src/PetNotch.Platform.Windows`, on `StateSource<T>`. `Start` begins to listen and returns the value at that moment, `Stop` leaves nothing behind, and `Publish` can be called from any thread. [`PowerService`](../src/PetNotch.Platform.Windows/Power/PowerService.cs) is a good example. For functions of Win32, write their names in `NativeMethods.txt`, and their declarations are generated from the metadata of Microsoft.
3. Register it in `AddWindowsServices`, in `Composition.cs`.
4. Add a fake to `tests/Shared/PlatformFakes.cs`. It takes one line.
5. Separate reading from understanding. If the answer of Windows needs interpretation, do it in a function that can be tested with recorded values, as `PowerService.Interpret`.
6. Add a row to [WINDOWS_API_MAPPING.md](WINDOWS_API_MAPPING.md).

Only documented interfaces, without administrator rights, and without touching other processes.

## Options of your own

1. Add a record to `PetNotchSettings`, with its defaults: `public MonitorSettings Monitors { get; init; } = new();`
2. If a value can be out of range, bring it back in `SettingsNormalizer`. The file can be edited by hand.
3. Add rows to a page of `src/PetNotch.UI/Settings/Pages`. A row is one line: `section.Switch(key, read, write)`.
4. Ask for `ISettingsService` in your constructor. Watch it only if you must do something at once when it changes.

A new option needs no migration, because what is missing in the file takes its default. Changing the meaning of one that exists does: see `SettingsMigrator`.

## Before the pull request

- [ ] `scripts\test.ps1` passes, and your test fails without your code
- [ ] You saw it on Windows, turned on, turned off, and turned on again
- [ ] It says nothing when the program starts
- [ ] It uses no processor while nothing happens: **Settings**, **Performance** shows it
- [ ] Its words are in English and in Spanish
- [ ] Its buttons can be reached with the keyboard, and have a name
- [ ] The table of modules in the [README](../README.md) and the [CHANGELOG](../CHANGELOG.md) mention it

## Why there are no plug-ins

A module is part of the program, so adding one is a pull request. Loading libraries of others would let anyone who convinces a user to copy a file run code in their session. That needs isolation and permissions, and it is better not to have it than to have it badly done. The [roadmap](../ROADMAP.md) says what would have to happen first.
