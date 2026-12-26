# Troubleshooting

Opening PetNotch again, from the Start menu or from its file, always opens its settings. That is the way in when you cannot see anything else.

## Installing

### Windows says that it protected your PC

Windows warns about programs that few people have downloaded and that have no digital signature. The packages of PetNotch are not signed yet. Your browser may ask whether to keep the file, for the same reason.

First, make sure that the file is the one we published. This has to give the same number that `SHA256SUMS.txt` has on the page of the release:

```powershell
Get-FileHash .\PetNotch-Setup-x64.exe
```

Then choose **More info**, and **Run anyway**.

If there is no such button, *Smart App Control* or your organization only allows signed programs. PetNotch cannot run there until its packages are signed. We do not recommend turning off a protection for it.

### The installer says that PetNotch is still open

It asks the open copy to close and waits ten seconds. If that is not enough, right-click the icon in the notification area and choose **Exit**. If there is no icon, end `PetNotch.exe` in Task Manager. Then try again.

### A portable copy opens the settings of another one

An installed copy is already running, and only one runs at a time. Close it first.

### A portable copy forgets the settings

It saves them in the `Data` folder beside the program. It needs a folder where you can write, so not `Program Files`, and the file `portable.txt` beside `PetNotch.exe`. Without that file, it uses the same settings as an installed copy.

### It does not start with Windows

- Look at **Startup apps** in Task Manager. If PetNotch is disabled there, Windows does not start it. Turning the option of PetNotch off and on enables it again.
- If you moved a portable copy to another folder, Windows still looks for it in the old one. Turn the option off and on.

## The island

### It is not there

| Check | Where |
| --- | --- |
| **Show the island** is on | Settings, General |
| Nothing is in full screen on that monitor | Settings, General, **When an application is in full screen** |
| **When there is nothing to show** is not **Hide the island** | Settings, Appearance |
| It is not on another monitor | Settings, Appearance, **Monitor** |

### It hides, but nothing is in full screen

PetNotch hides when the active window covers the whole monitor of the island, taskbar included. Some programs do that without saying it, such as games in a borderless window or virtual machines. Choose **Leave it as it is** if you prefer to see it over them.

### It is over something that I need

Change **Distance from the top**, **Distance from the center**, or its size in **Settings**, **Appearance**. The button with a line, at the top right of the open panel, minimizes it until you click it.

### The icon is not in the notification area

Windows puts new icons behind the arrow **^**. Drag it out, or turn it on in the settings of Windows: **Personalization**, **Taskbar**, **Other system tray icons**.

### It moves in jumps, or does not move

- If it does not move at all, **Reduce motion** is on, or it follows Windows and **Animation effects** is off there.
- If it is less smooth than before, the computer is saving energy, and PetNotch goes down to 30 frames per second. See **Save energy** in **Settings**, **Performance**.
- If your monitor is faster than 60 Hz, a higher **Limit of frames per second** looks smoother, and uses more of the processor.

### The pet only sleeps

It rests while the computer saves energy, and it neither runs nor jumps in focus mode. The longer you ignore it, the more it sleeps. Move the pointer over it.

## Its modules

### It stopped because of an error

Turn it off and on in **Settings**, **Modules**. If it happens again, please [tell us](#telling-us).

### The music does not appear

PetNotch sees the players that share what they play with the media controls of Windows. To check it, press a media key, or open the quick settings of Windows with **Windows + A** while it plays. If the player does not appear there, Windows does not know about it, and PetNotch cannot. Some players have an option for it, with names such as *media keys* or *system media controls*.

### The battery of my headphones does not appear

Windows only lets applications read the battery of Bluetooth *Low Energy* devices, such as many mice, keyboards, and pens. Most headphones use classic Bluetooth. The settings of Windows show their battery through an interface that is not public, so it could stop working any day. PetNotch does not use it.

### There is no battery card

That is right on a computer without a battery.

### A piece of news did not appear

- In focus mode, only events of high and critical priority appear.
- When several things happen at once, the one with the highest priority is shown. You can change the priorities in **Settings**, **Modules**, **More options**.

### A reminder arrived late

PetNotch has to be open, and the computer awake. What was due in the meantime appears as soon as both are true again.

### A shortcut does nothing

No shortcut is set until you choose it in **Settings**, **General**. If it says **Another application is using that combination**, Windows gave it to that application first. PetNotch offers another one that is free.

## Its files

### Settings were damaged

Something wrote `settings.json` in a way that PetNotch does not understand. It kept what it could read, and copied the original beside it with the date in its name, such as `settings.20261223-104200.json`. If you were editing it by hand, compare both.

### My pet pack is not accepted

The message says what is wrong, and nothing was installed. [PET_PACKS.md](PET_PACKS.md) has the limits. The most common reason is compressing the folder instead of the files in it.

### Starting again

**Settings**, **General**, **Restore the default settings** keeps your reminders and your pets. To forget everything, close PetNotch and delete `%LOCALAPPDATA%\PetNotch`.

## Telling us

[Open an issue](https://github.com/Tinoco06/PetNotch/issues/new/choose) and tell us:

- What you did, what happened, and what you expected.
- The version of PetNotch, in **Settings**, **About**, and the one of Windows: press **Windows + R** and write `winver`.
- Your monitors, with their resolution and scale, if it is about how something looks.
- The log: **Settings**, **Performance**, **Activity log**. An empty folder means that PetNotch noticed no error. Everybody can see what you paste in an issue, so read it first.

If it is about security, follow [SECURITY.md](../SECURITY.md) instead: do not open an issue.
