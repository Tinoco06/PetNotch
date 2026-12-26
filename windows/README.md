<p align="center"><img src="assets/branding/petnotch.png" width="112" alt=""></p>

<h1 align="center">PetNotch for Windows</h1>

<p align="center">A small island for your desktop, with a pet living in it.<br>Do you have a MacBook? <a href="../README.md">There is a version for its notch</a>.</p>

It sits at the edge of the screen. It shows for a moment what has just changed, and opens into a panel with what you use: music, volume, timers, reminders, the calendar, and how your computer is doing.

It is free and open source. It works without an account, without the internet, and without administrator rights, and [it does not tell anybody anything about you](docs/PRIVACY.md).

![The island at rest, with the volume, a song, a mouse that connects, its two small previews, a reminder, and a countdown](docs/images/island.png)

## What it does

| | On the island | In the panel |
| --- | --- | --- |
| **Media** | What is playing, and how far it is | The cover, the position, and the controls, for any player that shares them with Windows |
| **Volume** | The level when it changes, and a new output | A slider, and mute |
| **Battery** | The charger, and warnings at the levels you choose | The charge, and the time that is left |
| **Network** | A connection that is lost, or comes back | Its name, and whether it reaches the internet |
| **Bluetooth** | A device that connects or disconnects | The connected ones, with their battery if they share it |
| **Timers** | The time that is left | A countdown, a stopwatch, and a pomodoro |
| **Reminders** | The note, at its time | The list. They can repeat |
| **Clock and calendar** | The time, while nothing else happens | The month, and the time in other cities |
| **Performance** | | The processor, the memory, the graphics card, the disk, the network, and the battery |
| **Quick actions** | | Windows tools, and your own programs |

You can turn off any of them, and say how important each one is.

<p align="center"><img src="docs/images/settings.png" width="560" alt="The settings, with a switch for each of the ten features"></p>

- **It does not get in the way.** It never takes the focus from what you are doing. It goes where you want on any monitor, and hides when something is in full screen. In focus mode, only what matters appears.
- **It rests.** While nothing moves, nothing is drawn. [The measurements](docs/PERFORMANCE.md) say how much it uses.
- **It is for everybody.** Light, dark and high contrast themes, large text, reduced motion, the whole panel from the keyboard, and names for screen readers. In English and Spanish.
- **It has company.** Choose between Nori the seal pup, Coco the dalmatian, Milo the cat, Pipo the penguin, and Tango the crab. They walk, play, sleep, and react to the music and to you. [Draw your own](docs/PET_PACKS.md), or do without them.

![Nori, Coco, Milo, Pipo, and Tango, playing beside the clock](docs/images/pets.png)

![The four pages of the panel: now, calendar, focus, and computer](docs/images/panel.png)

<sub>The program itself drew these pictures, with invented data. There is no recording yet.</sub>

## Installing it

Version 0.1.0 is not published yet. Until it is, you can [build it](#building-it).

1. Download it from [Releases](https://github.com/Tinoco06/PetNotch/releases?q=windows&expanded=true), where the versions for Windows have a tag that begins with `windows-v`:
   - **`PetNotch-Setup-x64.exe`** installs it for your user and opens it. It asks nothing.
   - **`PetNotch-Portable-x64.zip`** needs no installation. Extract it and open `PetNotch.exe`: it keeps everything in its own folder.
2. Windows will warn you, because the packages are not signed yet. [Check that the file is ours](docs/TROUBLESHOOTING.md#windows-says-that-it-protected-your-pc) before you go on.
3. The island appears at the top of your main monitor. Point at it to see more, click it to open the panel, and right-click it for its menu, where the settings are.

To update it, install the new version over the old one. Your settings stay. To remove it, use **Installed apps**, in the settings of Windows. It asks whether to delete your settings too. A portable copy is removed with its folder.

If something does not work, look at [Troubleshooting](docs/TROUBLESHOOTING.md).

### What you need

| | |
| --- | --- |
| **Windows 11,** 64-bit (x64) | It is made and tried here |
| **Windows 10 22H2,** 64-bit (x64) | It should work, but nobody has tried it yet |
| **Windows 11 on ARM64** | It compiles, but nobody has tried it, and there are no packages |

It takes about 160 MB of disk. Everything it needs is included. [What has been tried, and on what](docs/DEVELOPMENT_STATUS.md), is written down, and so is what has not.

## Your privacy

- No telemetry, no advertising, no account.
- It only uses the internet to look for a new version, if you ask it to. It never downloads or installs anything by itself.
- It does not know what you type, does not look at your screen, and does not read your notifications.
- Your settings and reminders stay in a folder of your computer, in files that you can read.

[PRIVACY.md](docs/PRIVACY.md) has all the details, and [SECURITY.md](SECURITY.md) says how to report a problem.

## Building it

You need Windows and Git. In PowerShell:

```powershell
git clone https://github.com/Tinoco06/PetNotch.git
cd PetNotch\windows
scripts\setup.ps1 -InstallSdk   # checks the computer, and gets the .NET 10 SDK if it is missing
scripts\run.ps1                 # builds it and opens it, with settings of its own
scripts\test.ps1                # runs every test
scripts\package.ps1             # makes the installer and the portable package
```

[Your first hour](docs/ONBOARDING.md) goes from here to your first change.

### How it is made

C#, .NET 10 and WPF, with [very few libraries](THIRD_PARTY_NOTICES.md). What to show is decided by plain code that does not know Windows, and that is why it can be tested without a screen:

| Project | What it does |
| --- | --- |
| `PetNotch.Core` | The rules: states, events, positions, animation, and settings |
| `PetNotch.Modules` | The ten features of the table above |
| `PetNotch.Pets` | How pets behave, and their packs |
| `PetNotch.Platform.Windows` | Everything that is asked of Windows, always through documented functions |
| `PetNotch.Infrastructure` | Files, updates, and one copy at a time |
| `PetNotch.UI` | What you see |
| `PetNotch.App` | Puts it all together |

[ARCHITECTURE.md](docs/ARCHITECTURE.md) follows an event from a volume key to the screen.

## Taking part

You can help without writing code: [tell us what fails](https://github.com/Tinoco06/PetNotch/issues/new/choose), try it on a laptop or with several monitors, draw a pet, or translate it. [CONTRIBUTING.md](CONTRIBUTING.md) says how, and [ROADMAP.md](ROADMAP.md) where we are going.

| To | Read |
| --- | --- |
| Add a feature | [MODULES.md](docs/MODULES.md) |
| Draw a pet | [PET_PACKS.md](docs/PET_PACKS.md) |
| Write a test | [TESTING.md](docs/TESTING.md) |
| Try a version before it is published | [QA_CHECKLIST.md](docs/QA_CHECKLIST.md) |
| Publish a version | [RELEASING.md](docs/RELEASING.md) |
| Know which functions of Windows it uses, and why | [WINDOWS_API_MAPPING.md](docs/WINDOWS_API_MAPPING.md) |

## License and thanks

PetNotch is under the [MIT License](LICENSE), drawings included.

PetNotch was born on the Mac, by the hand of Tinoco06. The idea of a pet that lives beside what the computer tells you comes from there, and so do Milo, Coco, and Pipo. Both versions share the name and [the format of the pets](docs/PET_PACKS.md). The code is not the same: we [studied that version first](docs/REFERENCE_ANALYSIS.md), and designed this one for Windows. [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) lists everything it is built on.

PetNotch has no relation with Apple or Microsoft.
