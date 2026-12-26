# QA checklist

What a person checks before publishing a version, because no test can. Use the packages that the workflow made, and not a build of your own.

It takes about an hour on one computer. No computer has everything, so say what you could not check: that is a result too. Write down the version, the build of Windows (`winver`), and the monitors with their scale, and add what you found to [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md).

## Installing

- [ ] Opening `PetNotch-Setup-x64.exe` is enough. It asks nothing, not even for an administrator, and leaves PetNotch open. Windows may warn that it does not know it.
- [ ] The island appears and says hello. The icon is sharp in the notification area, in the Start menu, and in the list of installed applications.
- [ ] Installing it over the previous version, with PetNotch open, closes it, keeps every setting, and opens the new one.
- [ ] Going back to the previous version asks first.
- [ ] The portable package opens from any folder where you can write, and leaves its files only in its folder.
- [ ] Uninstalling closes it, removes its shortcuts, and asks whether to delete the settings. Answer *No*, install again: they are still there.

## The island

- [ ] It is centered at the top of the main monitor, and sharp.
- [ ] Resting the pointer on it shows the preview. Passing over it quickly does not.
- [ ] A click opens the panel. It closes by itself half a second after the pointer leaves it.
- [ ] Opened from the keyboard, the panel closes with **Esc**, or with a click anywhere else.
- [ ] Opening it in the middle of closing, and the opposite, changes direction without a jump.
- [ ] A right click opens the menu, and every option does what it says.
- [ ] You can click on what is beside the island, as close to it as you like, through its shadow.
- [ ] Several events in a row (volume, a device, a reminder) appear in order, and none is repeated.

## The focus

- [ ] While you type in a document, change the volume and pause the music with their keys. No letter is lost.
- [ ] The panel opens with a click while a document is active. The document still has the focus when it closes.
- [ ] The panel opens with the shortcut, and **Esc** closes it. You can go on typing where you were. If that window closes in the meantime, you can type in the next one.
- [ ] It does not appear in **Alt + Tab**, in the task view, or in the taskbar.

## Monitors

For each combination that you have: 100 %, 125 %, 150 %, 175 % and 200 %, a monitor in portrait, two monitors with different scales, and the taskbar at the top or on a side in Windows 10.

- [ ] The island is centered, whole, and sharp. The pixels of the pet are all the same size.
- [ ] Changing the scale or the resolution with PetNotch open puts it in its place again.
- [ ] Moving it to another monitor, in **Settings**, **Appearance**, works at once.
- [ ] Disconnecting that monitor takes it to the main one. Connecting it again brings it back.
- [ ] It is in every virtual desktop.

## Full screen

- [ ] A video of the browser in full screen hides it, and leaving full screen brings it back.
- [ ] A game hides it too, in exclusive mode and without borders. The game does not lose the focus, and its protection does not complain.
- [ ] A maximized window does not hide it. Neither does a full screen on another monitor.
- [ ] With **Minimize it** and **Leave it as it is**, it does that instead.

## The modules

- [ ] **Volume:** it follows the keys, the mixer of Windows, and a change of output, for example when headphones are connected.
- [ ] **Media:** title, artist and cover of two different players. Pause, next, previous, and the position work, and PetNotch notices what you do in the player.
- [ ] **Battery,** on a laptop: connecting and disconnecting the charger appear at once. The percentage is the one of Windows. The warnings appear once each.
- [ ] **Bluetooth:** a device that connects and disconnects appears with its name, and with its battery if it is *Low Energy*.
- [ ] **Network:** turning Wi-Fi off and on. A network without internet says so.
- [ ] **Performance:** its values are close to those of Task Manager.
- [ ] **Timers:** a countdown, with the island hidden, ends with a sound and a notification. A pomodoro changes phase. Restarting PetNotch does not lose any of them.
- [ ] **Reminders:** one for the next minute, and one that repeats.
- [ ] **Clock:** the calendar starts the week as Windows does. The cities have the right time.
- [ ] **Quick actions:** the four of Windows, and a program of yours.
- [ ] Turn each one off: its card disappears, and nothing of it appears again. Turn it on: it works without restarting.

## The pet

- [ ] It walks along the line, rests, and sleeps if nobody pays attention to it. It never covers a text.
- [ ] It reacts to the pointer, to a click, and to being petted.
- [ ] Changing it for each of the others, and hiding it. Everything else works without it.
- [ ] A pack made with [PET_PACKS.md](PET_PACKS.md) can be imported and removed. A `.zip` with something else is rejected, and it says why.

## Windows around it

- [ ] Locking the session hides it, and unlocking brings it back.
- [ ] After a night of sleep, the clock is right, the music and the volume are followed, and the island is in its place.
- [ ] Restarting *Windows Explorer* in Task Manager brings the icon back.
- [ ] With **Start with Windows**, it is there after signing in, without opening anything else.
- [ ] Turning it off in **Startup apps** of Task Manager is respected, and the settings say so.

## For everybody

- [ ] With only the keyboard: every setting can be reached and changed, and you always see where you are. Set a shortcut to open the panel, and use it whole.
- [ ] With *Narrator* (**Windows + Ctrl + Enter**): every button says what it does, and switches say whether they are on.
- [ ] Light theme, dark theme, and each contrast theme: everything can be read.
- [ ] Text size at 225 %, in the accessibility settings of Windows: no text is cut.
- [ ] The same with the monitor at 200 % and a taskbar that hides itself: the four edges of the panel are there, and the taskbar and the notifications of Windows still appear.
- [ ] Without **Animation effects** in Windows, nothing moves, and everything still works.
- [ ] In Spanish: nothing remains in English, and nothing is cut.

## Resources

- [ ] `scripts\benchmark.ps1` stays close to the results of [PERFORMANCE.md](PERFORMANCE.md).
- [ ] After a day in use, Task Manager shows about the same memory as after the first hour, and 0 % of the processor while nothing moves.
- [ ] **Settings**, **Performance**, **Activity log** has no error that nobody can explain.
