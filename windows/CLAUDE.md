# Notes for coding agents

This folder is the Windows version of PetNotch: C#, .NET 10, WPF. The root of the repository is the Mac version, in Swift, and its `CLAUDE.md` is about that one. Do not change its files from here.

Run the commands from this folder. [ARCHITECTURE.md](docs/ARCHITECTURE.md) says who decides what, and [CONTRIBUTING.md](CONTRIBUTING.md#the-code) how the code is written. This page only has what is easy to get wrong.

## Commands

```powershell
scripts\build.ps1                      # a warning is an error
scripts\test.ps1 [-Coverage]           # every test
scripts\run.ps1 [--settings]           # opens it, with its data in artifacts\data
dotnet format --verify-no-changes
```

To run a few tests, build and call the program of the project: `artifacts\bin\PetNotch.Core.Tests\debug\PetNotch.Core.Tests.exe -class PetNotch.Tests.PlacementTests`.

## Where things go

| To change | Look in |
| --- | --- |
| Which event is seen, or the state of the island | `src/PetNotch.Core/Island` |
| What a feature says | `src/PetNotch.Modules/<feature>` |
| How it looks | `src/PetNotch.UI/Island/Templates`. Each view has the name of its class and its place, such as `VolumePanel.Panel` |
| Something asked of Windows | A contract in `src/PetNotch.Core/Platform`, and its class in `src/PetNotch.Platform.Windows` |
| A setting | `PetNotchSettings`, its limits in `SettingsNormalizer`, and its row in `src/PetNotch.UI/Settings/Pages` |
| A text | `Strings.resx` **and** `Strings.es.resx`. A test compares them |
| Which class does each job | `src/PetNotch.App/Composition.cs` |

## Rules that the compiler does not check

- **Time comes from `TimeProvider`,** and waiting is an `Alarm`. No `DateTime.Now`, no `Task.Delay`, and no timer that repeats while nothing happens.
- **Answers from Windows arrive on other threads.** They go through `StateSource<T>`, which takes them to that of the interface.
- **Do not take the focus.** The island is `WS_EX_NOACTIVATE`, and only the panel opened from the keyboard is activated.
- **What starts, stops.** In a module, use `Watch`, `Listen` and `Own` instead of subscribing by hand.
- **Do not make up data.** What is not known is `null`, and it is shown as `—` or not at all.
- **Only documented functions of Windows,** through CsWin32: add the name to `NativeMethods.txt`. Nothing inside other processes.
- **The internet is only for `GitHubUpdateService`,** and only when the user asks.
- **Pet packs are data.** Everything in them is checked in memory before it is written.

## When testing

- The integration tests use the real Windows while somebody works on it. Do not add one that sends keys, moves the pointer, takes the focus, or touches the music of whoever is there.
- Some tests [only run by their name](docs/TESTING.md#those-that-only-run-when-you-ask), because they would be noticed. Ask before you run `HardwareTests`.
- Say what was compiled, what was tested, and what was seen working. They are three different things, and [DEVELOPMENT_STATUS.md](docs/DEVELOPMENT_STATUS.md) keeps them apart.

## Before finishing

Build, run every test, check the format, and update the document that talks about what changed. If users will notice it, add it to [CHANGELOG.md](CHANGELOG.md).
