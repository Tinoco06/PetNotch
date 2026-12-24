# Your first hour

This guide takes you from nothing to a change of your own, tested. It is for people who know C# and have never seen this project. You need Windows 11, or Windows 10 22H2.

## 1. Get it running

In PowerShell:

```powershell
git clone https://github.com/Tinoco06/PetNotch.git
cd PetNotch\windows
scripts\setup.ps1 -InstallSdk
scripts\run.ps1
```

The repository has two applications. The one for Windows is in the folder `windows`, and everything in this guide happens there. The rest is the one for the Mac.

The island appears at the top of your main monitor. To close it, right-click it and choose **Exit**.

- `setup.ps1` checks your computer and gets the packages. The version of the .NET SDK is fixed in `global.json`. If you do not have it, `-InstallSdk` installs it only for your user, and does not touch the others you may have.
- `run.ps1` keeps the settings in `artifacts\data`. It does not disturb the copy that you use every day, and both can be open at once.
- If PowerShell says that running scripts is disabled, allow them in that window: `Set-ExecutionPolicy -Scope Process RemoteSigned`.

These are the scripts you will use:

| To | Run |
| --- | --- |
| Build everything. A warning is an error | `scripts\build.ps1` |
| See it, or see its settings | `scripts\run.ps1`, `scripts\run.ps1 --settings` |
| Run every test | `scripts\test.ps1` |
| Fix the format | `dotnet format` |
| Make the installer and the portable package | `scripts\package.ps1` |

`Get-Help scripts\test.ps1 -Detailed` tells the options of any of them. When the SDK is only for your user, the scripts find it but `dotnet` alone does not: add `%LOCALAPPDATA%\Microsoft\dotnet` to your `PATH`.

## 2. Find your way

| Folder | What is there | Start with |
| --- | --- | --- |
| `src/PetNotch.Core` | The rules: states, events, positions, animation, settings, and what is asked of each service | `Island/IslandCoordinator.cs` |
| `src/PetNotch.Modules` | The ten features | `Volume/VolumeModule.cs` |
| `src/PetNotch.Pets` | How pets behave, and their packs | `Behavior/PetBrain.cs` |
| `src/PetNotch.Platform.Windows` | Everything that talks to Windows | `Power/PowerService.cs` |
| `src/PetNotch.Infrastructure` | Files, updates, one copy at a time | `Settings/SettingsFile.cs` |
| `src/PetNotch.UI` | Everything that is seen | `Island/IslandStage.cs` |
| `src/PetNotch.App` | The start, and which class does each job | `Composition.cs` |
| `tests` | A project of tests for each part, and what they share | [TESTING.md](TESTING.md) |
| `assets` | The pets and the icon | `art/nori` |
| `installer`, `scripts` | Packages and automation | `scripts/common.ps1` |
| `../.github` | What GitHub does with each change. The files of this version begin with `windows` | `workflows/windows-ci.yml` |

To see how they work together, put a breakpoint in `VolumeModule` and press a volume key. [ARCHITECTURE.md](ARCHITECTURE.md) explains the rest of the way.

## 3. Make a change

Let us add a city to the clocks.

1. In `src/PetNotch.Modules/Clock/WorldClock.cs`, add `"Europe/Stockholm"` after `"Europe/Rome"`.
2. Run `scripts\run.ps1 --settings`. In **Modules**, open the options of **Clock and calendar**, and look at the cities you can add: Stockholm is there.
3. Change the language to Spanish in **General**, and look again. It should say *Estocolmo*, and it does not. Names that change with the language come from the texts, so add this line to `src/PetNotch.Core/Localization/Strings.es.resx`:

   ```xml
   <data name="City.Europe/Stockholm" xml:space="preserve"><value>Estocolmo</value></data>
   ```

4. Run `scripts\test.ps1`. One test fails, `Every_language_has_the_same_texts_with_the_same_gaps_to_fill`, because English does not have that text. Add it to `Strings.resx`, with `Stockholm`, and run the tests again.

That is how work goes here: a small change, a test that notices when something is missing, and a look at the real thing.

While you work, run only the tests of what you touch:

```powershell
dotnet test --project tests\PetNotch.Modules.Tests --filter-class PetNotch.Tests.ClockModuleTests
```

## 4. Look inside

Open `PetNotch.slnx` in your editor, and start `PetNotch.App` with the arguments `--data <some folder>`. Without them it uses the settings of the copy that you use every day.

| If | It is because |
| --- | --- |
| Nothing new appears when you start it | A copy with the same `--data` is already running, and has opened its settings |
| The build fails for a detail of style | Warnings are errors. `dotnet format` fixes most of them |
| Restoring fails with `NU1004` | You changed a package. `dotnet restore --force-evaluate` updates the lock files, which are part of the change |
| Something went wrong and you do not know what | The folder that you gave to `--data` has the errors, in `Logs` |

## 5. Where to go now

| You want to | Read |
| --- | --- |
| Add a feature | [MODULES.md](MODULES.md) |
| Draw a pet | [PET_PACKS.md](PET_PACKS.md) |
| Know why something is the way it is | [ARCHITECTURE.md](ARCHITECTURE.md) |
| Test what you write | [TESTING.md](TESTING.md) |
| Send your change | [CONTRIBUTING.md](../CONTRIBUTING.md) |
| Find something to do | [ROADMAP.md](../ROADMAP.md) |
