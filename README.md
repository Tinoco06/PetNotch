<div align="center">

<img src="docs/images/icon.png" width="128" alt="PetNotch icon: a pixel art cat sitting under the notch">

# PetNotch

**Your MacBook's notch, with a pet living next to it.**

Try it in your browser, without installing anything: **[petnotch.site](https://petnotch.site)**, also [in Spanish](https://petnotch.site/es/)

On Windows? There's a version for you too: [install it](https://petnotch.site/windows/), or [read about it](windows/README.md) first.

It tells you what you'd otherwise go looking for, and stays out of the way the rest of the time.

![macOS 26+](https://img.shields.io/badge/macOS-26%2B-black) ![Swift 6](https://img.shields.io/badge/Swift-6-F05138) ![MIT license](https://img.shields.io/badge/license-MIT-blue)

<img src="docs/images/notch.png" width="720" alt="A 25-minute timer counting down in the notch, with Milo the cat sitting beside it">

</div>

## Meet the pets

<div align="center">

| <img src="docs/images/milo.png" width="128" alt="Milo, an orange cat, sitting, walking, playing and sleeping"> | <img src="docs/images/coco.png" width="128" alt="Coco, a dalmatian, sitting, walking, playing and sleeping"> | <img src="docs/images/pipo.png" width="128" alt="Pipo, a penguin, standing, walking, playing and sleeping"> | <img src="docs/images/nori.png" width="128" alt="Nori, a seal pup, resting, walking, playing and sleeping"> | <img src="docs/images/tango.png" width="128" alt="Tango, a crab, standing, walking, playing and sleeping"> |
|:---:|:---:|:---:|:---:|:---:|
| **Milo** | **Coco** | **Pipo** | **Nori** | **Tango** |

</div>

Pick one. It comes out from behind the notch, walks a little, sits down and falls asleep. Click it and it jumps, double-click it and it plays. It also reacts to what's going on: it dances to your music, naps while your timer runs and celebrates when a task is done.

## What the notch does

<table>
<tr>
<td width="50%" valign="top">
<img src="docs/images/battery.png" alt="The notch showing 78%, 6 hours 20 minutes left"><br>
<b>Battery time</b><br>
Hover to see how long you have left. Plug in the charger and a green light runs up the edge of the screen into the notch.
</td>
<td width="50%" valign="top">
<img src="docs/images/alert.png" alt="The notch saying my-app is done, outlined in green, while Coco plays"><br>
<b>Task alerts</b><br>
Know when Claude Code finishes, fails or needs you, or when any other long command ends. <a href="#task-alerts">Set it up</a>
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="docs/images/panel.png" alt="The open panel, on its focus page, with the timer, a running pomodoro and a reminder"><br>
<b>Focus</b><br>
Timer, stopwatch and pomodoro. The moon is focus mode: only what matters appears. The pomodoro turns it on while you work.
</td>
<td width="50%" valign="top">
<img src="docs/images/calendar.png" alt="The calendar page, with the month and the time in Madrid, Tokyo and Los Angeles"><br>
<b>Calendar</b><br>
The month at a glance, and the time in up to three other cities.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="docs/images/music.png" alt="The notch showing the song Clair de lune, while Pipo dances"><br>
<b>Music</b><br>
What's playing in Music or Spotify, with its buttons. Your pet dances when a song starts.
</td>
<td width="50%" valign="top">
<b>Reminders</b><br>
Type them in the notch the way you'd say them, in English or Spanish: <i>call Ana tomorrow at 9</i>, <i>water the plants every monday at 8 am</i>. They're kept on your Mac, and wait for you if you're away.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<img src="docs/images/recording.png" alt="The notch showing a red dot and 42 seconds while it records the screen"><br>
<b>Screen recording</b><br>
Record the screen or a single window, with the Mac's sound, your voice, both or neither, and stop from the notch. Videos go to Movies › PetNotch.
</td>
<td width="50%" valign="top">
<b>Keyboard shortcuts</b><br>
Open the panel, write a reminder, turn on focus mode or record the screen from any app. You choose the keys.
</td>
</tr>
</table>

You can turn each part on or off in Settings. In English and Spanish, following your Mac's language.

## Install

Open Terminal and paste this:

```bash
git clone https://github.com/Tinoco06/PetNotch.git; cd PetNotch && git pull && ./scripts/install.sh
```

It builds the app on your Mac, which takes from one to three minutes, puts it in Applications and opens it. If something is missing, it tells you what to do. Then paste the same line again.

**You need** an Apple silicon Mac with macOS 26 or later, and Apple's free Command Line Tools. If you don't have them, run `xcode-select --install` first and wait for it to finish.

**No notch?** On a MacBook Neo, an iMac or an external display, PetNotch draws one at the top of the screen, and your pet lives next to it.

- **Settings:** use the menu bar icon, or open the app again.
- **Update:** in the same folder, `git pull && ./scripts/install.sh`
- **Uninstall:** quit PetNotch from its menu bar icon and move it from Applications to the Trash. If you use task alerts, remove their hooks too.

<details>
<summary>Why isn't there a file to download?</summary>

macOS blocks downloaded apps unless their author pays for an Apple developer account. An app built on your own Mac opens normally, and you can read every line of it first.

</details>

## Task alerts

Any script can send an alert to the running app. The kinds are `done`, `failed` and `waiting`:

```bash
make; /Applications/PetNotch.app/Contents/MacOS/ProjectIsland notify done "My build"
```

<details>
<summary><b>Connect Claude Code</b></summary>

Add these [hooks](https://code.claude.com/docs/en/hooks) to `~/.claude/settings.json`, keeping whatever is already there:

```json
{
  "hooks": {
    "Stop": [{ "hooks": [{ "type": "command", "async": true, "command": "app=/Applications/PetNotch.app/Contents/MacOS/ProjectIsland; [ ! -x \"$app\" ] || \"$app\" notify claude" }] }],
    "StopFailure": [{ "hooks": [{ "type": "command", "async": true, "command": "app=/Applications/PetNotch.app/Contents/MacOS/ProjectIsland; [ ! -x \"$app\" ] || \"$app\" notify claude" }] }],
    "Notification": [{ "matcher": "permission_prompt|elicitation_dialog|agent_needs_input", "hooks": [{ "type": "command", "async": true, "command": "app=/Applications/PetNotch.app/Contents/MacOS/ProjectIsland; [ ! -x \"$app\" ] || \"$app\" notify claude" }] }]
  }
}
```

They run in the background and never hold Claude up.

</details>

Only the name of the project folder and the app it runs in are sent, and only within your Mac. macOS lets other apps you have open see that message.

## Light and private

- **No network access, no telemetry, no dependencies.**
- **Only two permission prompts, and only if you use them:** the buttons that control your music, and the microphone, to add your voice to a recording. macOS asks the first time, and again after each update.
- **It never watches your screen.** To record, you pick what in macOS's own window, and PetNotch gets just that until you stop. Videos stay on your Mac.
- **Under 0.1% CPU and about 15 MB of memory** on a MacBook Air M5, or about 45 MB once you have opened Settings. macOS does the actual drawing, and that cost isn't included. Nothing is drawn while the pet is behind the notch, and a sleeping pet stops moving after about 24 seconds.

## Good to know

This is version 1.2. It's in daily use on a 15" MacBook Air with macOS 26.6. Other Macs have had less testing, so if something looks off on yours, [open an issue](https://github.com/Tinoco06/PetNotch/issues) with your model and macOS version.

## Contributing

```bash
./scripts/run.sh     # build and open
./scripts/test.sh    # run the tests
```

**Adding a pet** takes no code: add a folder to `Resources/Pets/` with its sprites and a `manifest.json`. **Adding a feature** takes a folder in `Sources/ProjectIsland/Modules/` and one line in `ModuleRegistry`.

The code is in English and the documentation is in Spanish: [architecture](docs/ARCHITECTURE.md), [roadmap](docs/IMPLEMENTATION_PLAN.md), [how the Mac and Windows versions stay together](docs/INTEGRATION_PLAN.md), [technical research](docs/TECHNICAL_RESEARCH.md) and [pets](docs/LIVING_PETS.md), including how to change their art. The project was first called Project Island, and the code still uses that name.

## License

[MIT](LICENSE). The pet art is original and covered by the same license. Nori and Tango were drawn by Angelfmoncada for the Windows version.
