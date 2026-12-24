# Privacy

PetNotch works on your computer, for you. It has no account, no advertising, and no telemetry: nobody knows who uses it or how, its authors included. This document says when it uses the internet, what it reads, and what it keeps.

## The internet

PetNotch sends one kind of request, the one that looks for a new version, and only if you want it. It does it when you press **Settings**, **About**, **Check now**, or once a day if you turn on **Check once a day**. That is off until you turn it on.

| | |
| --- | --- |
| Where it goes | `https://api.github.com/repos/Tinoco06/PetNotch/releases` |
| What it says | `User-Agent: PetNotch`. Nothing about you, your computer, or the version you have |
| What GitHub sees | Your internet address, like any site you visit |
| What PetNotch does with the answer | It compares the newest version with yours, and shows its notes. It downloads and installs nothing |

All of it is in [GitHubUpdateService.cs](../src/PetNotch.Infrastructure/Updates/GitHubUpdateService.cs), the only file that uses the network. Links to GitHub open in your browser.

## What it reads

Everything in this table stays in memory while it is useful. It is not written to the disk, and it does not leave the program. A module that you turn off stops reading.

| It reads | For |
| --- | --- |
| The volume, and the name of the sound output | Showing it and changing it |
| The title, the artist, the cover, and the position of what is playing, and the name of the player | The music on the island. Only from players that already share it with Windows |
| The battery and the charger | Their warnings |
| The names of the connected Bluetooth devices, and the battery of those that say it | Showing them |
| The name of the network, and whether it reaches the internet | Showing it. PetNotch asks Windows, and sends nothing to find out |
| The use of the processor, the memory, the graphics card, the disk, and the network | The performance card, only while you are looking at it |
| The size, the position, and the kind of the active window | Knowing whether something is in full screen. Never its title, or what is in it |
| Whether the session is locked, the computer sleeps, or the display is off | Hiding, and stopping |
| The monitors, the colors, the text size, and the contrast themes of Windows | Looking right |

**The keyboard.** PetNotch does not know what you type. If you choose a shortcut, Windows tells it when you press that combination, and nothing else. All of them are released when it closes.

It does not use the camera, the microphone, the clipboard, or your location, and it does not capture the screen. It does not read the notifications of other applications.

## What it keeps

In `%LOCALAPPDATA%\PetNotch`. A portable copy uses the `Data` folder beside the program instead.

| File | What it has |
| --- | --- |
| `settings.json` | What you choose in the settings. That includes the programs of your quick actions, with their location |
| `State\reminders.json` | Your reminders |
| `State\timers.json` | The timers, so that they go on after a restart |
| `Pets\` | The pets that you have imported |
| `Logs\` | The errors, in two files of 512 KB at most |

When a file is damaged, PetNotch starts a new one and leaves the old one beside it, with the date in its name.

None of them is encrypted. Any program that you run can read them, so do not write a password in a reminder.

**The log** has errors, and the part of the program where they happened. It never has songs, names of networks or devices, reminders, or keys. An error may mention a file: the location of your user folder is replaced by `%USERPROFILE%`, so that it does not say your name. The log only leaves your computer if you share it. Read it before you do.

**The registry** has one value of PetNotch, if you choose to start it with Windows: `PetNotch`, in `HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Run`. The installer adds the usual entry in the list of installed applications.

## What Windows may keep

If a reminder or a timer ends when the island cannot be seen, PetNotch shows its text in a Windows notification. From then on it is up to Windows, which may keep it in its notification center or show it on the lock screen. You can turn this off in **Settings**, **Productivity**, **Use Windows notifications when the island is hidden**.

## What comes from others

A pet pack has images and a description, and cannot run anything. [SECURITY.md](../SECURITY.md) explains how it is checked.

Quick actions open the programs that you add, as if you double-clicked them. What those programs do is up to them.

## Removing everything

- **Installed:** uninstall PetNotch from the settings of Windows, and answer *Yes* when it asks whether to delete your settings too.
- **Portable:** turn off **Start with Windows** if you had turned it on, close PetNotch, and delete its folder.

## If this changes

Anything new that uses the internet will be off until you turn it on. This document and [CHANGELOG.md](../CHANGELOG.md) will say it before you do.
