# PetNotch

Turns the MacBook notch into a dynamic island, with a pixel art pet living next to it. A native Swift app with no dependencies, no permission prompts and no network access.

| <img src="docs/images/milo.png" width="160" alt="Milo, an orange cat, sitting, walking, playing and sleeping"> | <img src="docs/images/coco.png" width="160" alt="Coco, a dalmatian, sitting, walking, playing and sleeping"> | <img src="docs/images/pipo.png" width="160" alt="Pipo, a penguin, standing, walking, playing and sleeping"> |
|:---:|:---:|:---:|
| **Milo** | **Coco** | **Pipo** |

**Work in progress.** It runs, but on-screen testing isn't finished. So far it has only been tried on a 15" MacBook Air with macOS 26.6. The app is available in English and Spanish, following your Mac's language.

## What it does

- **Island:** hidden until something happens. It tells you when the charger is plugged in or out and when the battery is low. Hover to see how much battery time you have left, click to open the panel.
- **Timer:** start one from the panel and it counts down in the notch. The pet naps next to it and celebrates when time is up.
- **Task alerts:** the notch tells you when Claude Code finishes, fails or needs you, or when any other long command ends.
- **Pet:** pick Milo, Coco or Pipo. It comes out from behind the notch, walks a little, sits down and falls asleep. It reacts to clicks and petting.
- **Settings:** turn each part on or off, choose how active the pet is, and decide whether everything also shows over full-screen apps.

## Requirements

- An Apple silicon Mac with macOS 26 or later. Without a notch the app runs but shows nothing.
- Xcode Command Line Tools, to build it: `xcode-select --install`

## Install

There is no download yet, so you build it yourself:

```bash
git clone https://github.com/Tinoco06/PetNotch.git
cd PetNotch
./scripts/build-app.sh release
```

The app ends up in `build/PetNotch.app`. Move it to Applications and open it. To reach the settings, use the menu bar icon or open the app again.

## Task alerts

Any script can send an alert to the running app. The kinds are `done`, `failed` and `waiting`:

```bash
make; /Applications/PetNotch.app/Contents/MacOS/ProjectIsland notify done "My build"
```

For Claude Code, add these [hooks](https://code.claude.com/docs/en/hooks) to `~/.claude/settings.json`, keeping whatever is already there:

```json
{
  "hooks": {
    "Stop": [{ "hooks": [{ "type": "command", "async": true, "command": "app=/Applications/PetNotch.app/Contents/MacOS/ProjectIsland; [ ! -x \"$app\" ] || \"$app\" notify claude" }] }],
    "StopFailure": [{ "hooks": [{ "type": "command", "async": true, "command": "app=/Applications/PetNotch.app/Contents/MacOS/ProjectIsland; [ ! -x \"$app\" ] || \"$app\" notify claude" }] }],
    "Notification": [{ "matcher": "permission_prompt|elicitation_dialog|agent_needs_input", "hooks": [{ "type": "command", "async": true, "command": "app=/Applications/PetNotch.app/Contents/MacOS/ProjectIsland; [ ! -x \"$app\" ] || \"$app\" notify claude" }] }]
  }
}
```

They run in the background and never hold Claude up. Only the name of the project folder and the app it runs in are sent, and only within your Mac. macOS lets other apps you have open see that message.

## Resource use

On a MacBook Air M5, with the pet out and about, the app itself uses under 0.01% CPU and about 15 MB of memory. macOS does the actual drawing, and that cost isn't included. Nothing is drawn while the pet is behind the notch, and a sleeping pet stops moving after about 24 seconds.

## Development

```bash
./scripts/run.sh     # build and open
./scripts/test.sh    # run the tests
```

The code is in English and the documentation is in Spanish:

- [Architecture](docs/ARCHITECTURE.md)
- [Roadmap](docs/IMPLEMENTATION_PLAN.md)
- [Technical research](docs/TECHNICAL_RESEARCH.md)
- [Pets](docs/LIVING_PETS.md), including how to change their art

**Adding a pet** takes no code: add a folder to `Resources/Pets/` with its sprites and a `manifest.json`. **Adding a feature** to the island takes a folder in `Sources/ProjectIsland/Modules/` and one line in `ModuleRegistry`.

The project was first called Project Island, and the code still uses that name.

## License

[MIT](LICENSE). The pet art is original and covered by the same license.
