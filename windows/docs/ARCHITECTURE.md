# Architecture

PetNotch is one process and one executable, made of seven projects. This document explains who decides what, and the rules that keep it simple. To add something, start with [MODULES.md](MODULES.md) or [PET_PACKS.md](PET_PACKS.md).

## Projects

```mermaid
graph TD
  App[App<br/>startup, composition] --> UI[UI<br/>WPF windows and views]
  App --> Platform[Platform.Windows<br/>Win32, COM, WinRT]
  App --> Infrastructure[Infrastructure<br/>files, updates, instances]
  App --> Modules[Modules<br/>the ten features]
  UI --> Modules
  UI --> Pets[Pets<br/>behavior, packs]
  Modules --> Core
  Pets --> Core
  Platform --> Core
  Infrastructure --> Core
  UI --> Core[Core<br/>states, contracts, settings]
```

| Project | Knows about | Must not know about |
| --- | --- | --- |
| `PetNotch.Core` | States, events, placement, animation math, contracts of every service | WPF, Windows, files |
| `PetNotch.Modules` | Core | WPF, Windows |
| `PetNotch.Pets` | Core | WPF, Windows |
| `PetNotch.Infrastructure` | Core, files, HTTP, pipes | WPF |
| `PetNotch.Platform.Windows` | Core, Windows | WPF |
| `PetNotch.UI` | Core, Modules, Pets, WPF | Windows: it asks `IWindowManager` |
| `PetNotch.App` | Everything, to connect it | |

`Core`, `Modules`, `Pets` and `Infrastructure` target plain `net10.0`, so the compiler enforces most of this table.

## The path of an event

What happens when the user presses a volume key:

```mermaid
sequenceDiagram
  participant W as Windows
  participant A as AudioService
  participant M as VolumeModule
  participant C as IslandCoordinator
  participant S as IslandStage
  W->>A: OnNotify, on a thread of Windows
  A->>A: posts to the UI thread
  A->>M: AudioState
  M->>C: Post(IslandEvent)
  C->>C: EventScheduler: does it deserve the island?
  C->>C: IslandStateMachine: which state?
  C->>S: IslandSnapshot
  S->>S: lays out the content and animates the shape
  S->>C: CompleteTransition(id)
```

A module never touches a window. It says what happened and with which content; the rest is decided in one place.

## Who decides

**`IslandCoordinator`** is the only controller. Everything that can change the island enters through it: events of the modules, the pointer, the settings, the session, full screen, focus mode. Changes made while it is notifying wait in a queue, so every listener sees the same snapshots in the same order.

**`EventScheduler`** chooses the event. Highest priority first, temporary before persistent, recent before old. The same id updates an event instead of repeating it. A temporary event spends its time only while it is seen: if something more important interrupts it, it comes back, unless 10 seconds have made it old news. Events of high and critical priority never grow old, so a low battery warning waits until the film in full screen ends. An activity that the user dismisses does not return until it begins again. The queue holds 32 events at most.

**`IslandStateMachine`** chooses the state. It has no clock and no memory beyond the pointer: the same inputs at the same times give the same states.

| State | When |
| --- | --- |
| `Hidden` | Turned off, session locked, asleep, or display off |
| `FullscreenSuppressed` | A full-screen application, unless the user prefers otherwise |
| `Expanded` | The user opened the panel |
| `HoverPreview` | The pointer has been on it for 220 ms |
| `TemporaryEvent` | Something appears for a while |
| `Minimized` | The user minimized it, or prefers that beside a full-screen application |
| `PersistentActivity` | Something is going on: music, a timer |
| `Compact`, `Idle` | At rest, with the clock or only with the pet. The user can also choose `Minimized` or `Hidden` for this |
| `Transitioning` | On the way to any of them |

The table is in order of precedence. A transition has a number. The interface returns it when it finishes, and the number of an interrupted transition is ignored.

**`IslandLayout`** and **`IslandPlacement`** turn a state into a shape, and a monitor into a position. They are functions: numbers in, numbers out. That is how every scale, resolution and taskbar position is tested without having the monitors.

## Time

Nothing polls. Each owner has one `Alarm`, set for the next moment when something is due: an event expires, a pet changes frame, a clock changes minute. If nothing is due, the process sleeps.

- Logic uses monotonic time, which does not jump when the clock of Windows changes. Only the calendar, the clock and the reminders use the time of day.
- Clocks and alarms are checked again when the computer resumes or the user changes the time.
- Performance is measured once a second, and only while its page is on the screen.

## Listening to Windows

Every source of information is an `IStateSource<T>`: a current value and a subscription. The first subscriber starts listening to Windows and the last one stops it, so a module that is turned off costs nothing. Callbacks from other threads are posted to the UI thread before anyone sees them. All the state of `Core`, `Modules` and `Pets` lives on that thread, which is why it needs no locks.

`MessageWindow` is one hidden window that receives everything Windows only tells to windows: power, session, monitors, shortcuts, tray.

A module that throws does not take the others with it, whether it happens while it starts or stops, when something it watches changes, or when one of its alarms goes off. `ModuleRegistry` writes down the error, stops that module, removes its events from the island, and says so in the settings. Turning it off and on tries again. An error in one of its buttons only ends what that button was doing, and counts as any other unexpected error of the application.

## Drawing

`IslandWindow` is layered, never activates, and is always as large as the open panel. The island moves inside it. Transparent pixels let clicks through to whatever is behind. The shadow would catch them, so it has a window of its own.

`IslandStage` animates seven numbers together: width, height, corner radius, opacity, and the three that place the pet. Contents change in two layers: the new one rises a few pixels into its place while the old one fades. Springs keep their speed when they are interrupted, so a change of mind does not look like a jump.

`FrameAnimationService` owns the only frame clock. It exists while something moves, follows the limit the user chose, and goes down to 30 frames per second to save battery. With reduced motion, shapes change at once and only opacity fades.

**Text size.** Windows lets people ask for text up to 225 % larger. The island has no room to spare, so all of it grows together, up to what fits in the monitor. Its window has a transparent margin, so it can be larger than the desktop then. The settings window has room: there only the text grows, and its rows get taller.

**Colors.** `ThemeService` turns the preferences of the user and Windows into one `Palette`, which the views read as resources. In a contrast theme the palette comes from Windows, and what is chosen or under the pointer also gets an outline, because color alone would not be enough.

**Words.** They follow the language of the interface, while dates, times and numbers follow the regional format of Windows. They are two different settings for Windows too.

Text and icons are vectors. The pet is the exception: every pixel of its sprite covers a whole number of pixels of the monitor, so it stays sharp at any scale.

## The pet

`PetBrain` decides what to do next: a state machine with weighted dice that takes into account how long nobody has played with it, the music, focus mode and battery saver. `PetEngine` gives it time and circumstances, and publishes a `PetFrame` only when the drawing changes. Without an island to be seen on, the alarm is off.

The pet stands on the *tide line*, the line at the foot of the island. It never walks over controls because the layout gives it a stage of its own in every state.

## Settings

`PetNotchSettings` is one immutable record. A change is a function that returns another record. `SettingsService` announces it at once and writes it to disk a moment later, in another file that replaces the previous one. When a file cannot be understood, it is copied beside with the date, and the defaults are used. Values out of range are corrected when they are read, so nobody else has to check them. `SettingsMigrator` updates old formats step by step.

Timers and reminders have files of their own, because they are data and not preferences.

## Life of the process

1. `Program` looks for another copy. If there is one, it asks that copy to open its settings and leaves.
2. `Composition` describes every object. `Session` creates the island, and starts the modules.
3. An unexpected error is written down and the application goes on. More than five in a minute mean that it no longer works, and it closes with a message.
4. `Session` disposes everything in reverse order, and saves what is pending.

`--background` starts without calling attention, `--settings` opens the settings, `--quit` closes the running copy and waits, `--data <folder>` uses another place for the files.

## Decisions

| Decision | Instead of | Why |
| --- | --- | --- |
| WPF | WinUI 3 | Transparent windows that never activate work without a second runtime beside the program |
| Two windows | One with a shadow | Pixels of a shadow are not transparent, and would catch the clicks of what is under them |
| CsWin32, at build time | Handwritten declarations | Signatures come from the metadata of Microsoft. It adds nothing to the program |
| A folder with .NET inside | A single file | Assemblies stay mapped to disk instead of being copied to memory |
| Modules inside the program | Plug-ins | Loading code of strangers is a promise of security that the first version cannot keep |
| `System.Text.Json` by reflection | Generated serializers | One file at startup does not justify them |
| No sounds, images or fonts of others | | Icons come from the symbol font of Windows, which is already installed |

## Dependencies

At run time: `CommunityToolkit.Mvvm`, `Microsoft.Extensions.DependencyInjection` and `Microsoft.Extensions.Logging`. Versions are pinned in `Directory.Packages.props`, lock files record what each one brings, and the SDK is pinned in `global.json`.
