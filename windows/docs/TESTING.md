# Testing

What is tested, how, and how to write the next one. What a person has to look at is in [QA_CHECKLIST.md](QA_CHECKLIST.md), and the results of the last time are in [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md).

## Running them

```powershell
scripts\test.ps1              # all of them
scripts\test.ps1 -Coverage    # and fails if a project has less than 80 % of its lines covered
dotnet test --project tests\PetNotch.Core.Tests --filter-class PetNotch.Tests.PlacementTests
dotnet test --project tests\PetNotch.Core.Tests --filter-method "*priority*"
```

They take one or two minutes. Every test is in the namespace `PetNotch.Tests`, and the reports are left in `artifacts\test-results`.

You can go on using the computer meanwhile. The windows they open are drawn far outside your monitors, and never take the focus. Some tests do use the real Windows, so for an instant you may see an icon in the notification area, or a notification of *PetNotch tests*. They set the volume to the value it already has, take a combination of keys that nobody uses, and write only in a key of the registry of their own, `HKEY_CURRENT_USER\Software\PetNotch.Tests`, which they remove.

## What is where

| Project | Tests | With |
| --- | --- | --- |
| `PetNotch.Core.Tests` | States, priorities, positions for every scale and taskbar, animation, time, shortcuts, texts | Nothing of Windows |
| `PetNotch.Modules.Tests` | What each module shows, and when | Fakes of the services of Windows |
| `PetNotch.Pets.Tests` | Behavior, timing, and packs, including malicious ones | Packs made in memory |
| `PetNotch.IntegrationTests` | `Infrastructure`: files, updates, one copy at a time | Real files and pipes, and answers of GitHub made up |
| | `Interface`: the whole application, seen and used as a person does | The real interface, over a pretended Windows |
| | `Platform`: every service against the real Windows, and the reading of what other computers would answer | This computer, and recorded values |
| | `App`: starting, closing, and asking the copy that is running | `PetNotch.exe` itself |

`tests/Shared` has the fakes that they share. No test uses the network.

## Those that only run when you ask

These would be noticed, or measure instead of checking. They run by their name:

| Class | What it does | How to run it |
| --- | --- | --- |
| `HardwareTests` | Changes the volume for an instant from outside, and puts a silent player among the media controls of Windows, to check that PetNotch follows both | See below |
| `FrameTimes` | Measures the time between frames on the real screen | `scripts\benchmark.ps1` |
| `Pictures` | Draws the pictures of the documentation | `scripts\build-pictures.ps1` |

```powershell
scripts\build.ps1
$env:DOTNET_ROOT = "$env:LOCALAPPDATA\Microsoft\dotnet"   # only if the SDK is not installed for the whole computer
artifacts\bin\PetNotch.IntegrationTests\debug\PetNotch.IntegrationTests.exe -explicit only -class PetNotch.Tests.HardwareTests
```

Run `HardwareTests` after changing anything in the audio or the media services. Pause your music first.

## Writing one

**Its name is a sentence** that says what is true: `Battery_warns_once_per_level_with_growing_priority`. When it fails, the name alone tells what no longer works.

**Time does not pass by itself.** The logic receives a `TimeProvider`, and the test moves it with `FakeTimeProvider.Advance`. A test that sleeps is slow, and one day it fails for no reason. Those that wait for the real Windows wait for something to happen, with a generous limit, and never for a fixed time.

**Fakes instead of mocks.** A module gets a `FakePower`, and the test says what Windows would say:

```csharp
var power = new FakePower(Laptop);
using var module = new BatteryModule(power, new FakeSettings(), new KeyText());
var context = module.Run();

power.Set(Laptop with { Percent = 9 });
Assert.Equal(("Battery.Critical", Tone.Critical), (context.Last.Title, context.Last.Tone));
```

The fakes also count how many times someone starts and stops listening. A module that is turned off must have stopped.

**The interface is tested whole.** `host.Run(scene => …)` puts the application together as it really is, on its own thread. Only Windows, chance, and time are pretended. The test acts on the pretended Windows, lets everything settle, and reads what a person would read:

```csharp
[Fact]
public void A_change_of_volume_is_seen() => host.Run(scene =>
{
    scene.Audio.SetLevel(0.62);
    scene.Settle();
    Assert.Equal(["Volume", "62%"], scene.Window.Texts());
    scene.AssertFits();
});
```

`AssertFits` checks that every word is whole, that nothing goes out of the island, and that everything that can be used has a name for a screen reader. And if WPF complains about anything while the test runs, such as a binding to something that does not exist, the test fails.

**The answers of other computers** are tested without them. A service separates reading from understanding, and `InterpretationTests` gives the second part what a laptop, a monitor on the left, or a contrast theme would answer.

## Coverage

At least 80 % of the lines of each project, which `-Coverage` checks and the workflow of GitHub demands. It is a floor and not a goal: it says what nobody runs, and nothing about whether the rest is well tested. The generated code and the markup of the views do not count.

What talks to the audio, to Bluetooth and to the players has a row of its own, `PetNotch.Platform.Windows (devices)`, and no minimum, because how much of it runs depends on what the computer has connected and playing. After changing it, run [`HardwareTests`](#those-that-only-run-when-you-ask).

The other lines of that project that no test reaches are mostly answers that this computer does not give, such as a battery that runs out.

## What they cannot tell

A computer has one kind of battery, one set of monitors, and one version of Windows. Whether an animation feels right, or a sprite looks sharp at 175 %, has to be seen. That is what [QA_CHECKLIST.md](QA_CHECKLIST.md) is for.
