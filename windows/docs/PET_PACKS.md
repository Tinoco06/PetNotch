# Pet packs

A pet is a folder with a `manifest.json` and some PNG images. There is no code in it, and PetNotch does not need to be rebuilt to show it. The format is the one of the Mac version, so [the same pet can live in both](#on-the-mac-too). This guide takes you from an empty folder to a pet that other people can install.

## The smallest pet

One animation is enough:

```text
mochi/
  manifest.json
  idle.png
```

```json
{
  "schemaVersion": 1,
  "id": "mochi",
  "name": "Mochi",
  "author": "Your name",
  "license": "CC-BY-4.0",
  "version": "1.0.0",
  "minimumAppVersion": "0.1.0",
  "canvas": [16, 16],
  "clips": {
    "idle": { "file": "idle.png", "frames": 2, "fps": 2.5, "loop": true }
  }
}
```

You can add a `description`, a line of up to 200 characters: people read it when they point at the pet in **Settings**. The `name` is also a single line, of up to 40 characters, and so are the `author` and the `license`, of up to 80.

To try it:

1. Select both files, and compress them in a `.zip`. They go at the top of the file, not inside a folder.
2. Open PetNotch, **Settings**, **Pets**, **Import a pack**.

When something is wrong, PetNotch says what, and installs nothing. To see a change, import it again: it replaces the previous one. Your editor can check the manifest as you write if you add `"$schema"` with the path or the address of [pet-pack.schema.json](pet-pack.schema.json).

## Drawing it

- **Size.** The `canvas` is the width and the height, from 8 to 64 pixels, and all the frames of a pet have the same. The user chooses among three sizes, and every pixel of yours becomes a whole number of pixels of the monitor. That is why 16 to 24 pixels of height work best: in a taller one, two of the sizes can look the same.
- **Frames** go side by side in one image: three frames of 22 × 16 are a PNG of 66 × 16.
- **It looks to the right.** PetNotch turns it around to walk to the left. If an animation has letters, such as the z of someone who sleeps, `"mirrors": false` leaves it as it is.
- **Its feet are on the last row.** That is where the tide line is.
- **It is seen on dark and on light.** The island follows the theme of the user, so avoid relying on an outline that disappears in one of them.
- **Transparent background,** without half-transparent edges.

## Clips

A clip is an animation. Only `idle` is required. When a pet does not have one of the others, PetNotch uses the closest that it has.

| Name | When | Without it |
| --- | --- | --- |
| `idle` | Doing nothing | Required |
| `walk` | Going somewhere | `idle` |
| `run` | In a hurry, or something needs its place | `walk`, faster |
| `sit` | A long rest | `idle` |
| `sleep` | A nap, or the computer is saving energy | `sit` |
| `wake` | The nap is over | `idle` |
| `jump` | Because it wants to. Also when it is clicked twice | `play` |
| `curious` | Something appears, or the pointer comes near | `idle` |
| `play` | From time to time, and with music | `jump` |
| `react` | It is clicked | `jump`, `play` |
| `petted` | The pointer goes back and forth over it | `react`, `play` |

It does not need clips to come and go: PetNotch hides it behind the tide line.

Each clip has:

| Field | Meaning | Limits |
| --- | --- | --- |
| `file` | The image. Several clips can share one | Lowercase letters, digits, `-`, `_`, ending in `.png` |
| `frames` | How many there are in the image | 1 to 32 |
| `fps` | Frames per second | 0.1 to 30 |
| `loop` | `true` repeats it. `false` plays it once, and stays on the last frame | |
| `sequence` | Order of the frames, starting from 0. It holds or repeats them without drawing them again | Up to 256 steps |
| `laps` | Loops before it rests on the first frame. Endless by default | 1 to 1,000 |
| `speed` | Pixels per second at which its feet do not slide. Only for `walk` and `run` | 1 to 200 |
| `mirrors` | `false` if it must not be turned around | |

The first four are required. A clip that repeats, such as `play`, lasts three seconds or a little more each time, in whole loops.

**Let it rest.** Every change of frame wakes up the computer. With `laps`, `idle`, `sit` and `sleep` move for a while and then stay still, which costs nothing. Nobody notices the difference, except the battery.

For a blink from time to time, hold the first frame with `sequence`: `[0, 0, 0, 0, 0, 0, 1, 0]`.

## Character

`behavior` says how often it does each thing, compared with other pets: 1 is normal, 0 is never, 10 is the most.

```json
"behavior": { "run": 1.4, "sleep": 1.2, "jump": 0 }
```

It can be used with `idle`, `walk`, `run`, `sit`, `sleep`, `jump`, `curious` and `play`. The rest depends on the user: how active they want it, whether there is music, whether they are concentrating.

## On the Mac too

The Mac version reads the same manifest. It asks for a little more, and ignores what it does not know:

- These five clips: `idle`, `walk`, `play`, `react` and `sleep`.
- A `speed` in `walk`.

It has no way to import packs yet: a pet arrives with the application, in the folder `Resources/Pets` of the repository. In the other direction, a pet of the Mac only needs to say who made it to live in Windows: `schemaVersion`, `author`, `license`, `version` and `minimumAppVersion`. That is how Milo, Coco and Pipo came here.

## What PetNotch accepts

A pack comes from a stranger, so everything is checked in memory before anything is written:

- Only `manifest.json` and images with a simple name. Any other file, or a folder, rejects the pack.
- 4 MB for the `.zip`, 40 files, 1 MB for each one, measured while they are decompressed.
- Up to 32 clips.
- Images that Windows can decode, with exactly the size that the manifest says.
- An `id` that is not the one of a pet of PetNotch.
- A `schemaVersion` that this version understands, and a `minimumAppVersion` that is not newer than it.

It is installed in `%LOCALAPPDATA%\PetNotch\Pets\<id>`, or in `Data\Pets\<id>` for the portable version.

## Publishing it

Share the `.zip` wherever you like. Choose a license that lets people use it, and write in `author` who drew it. The characters of games, films and series belong to someone else, even when you draw them yourself.

## Adding it to PetNotch

A few pets come with the program. To propose one, open an issue with a picture first. Then:

1. Draw it as text in `assets/art/<id>/<clip>.txt`: one line per row, one letter per pixel, a dot where it is transparent, and a space between frames. `palette.txt` gives a color to each letter. This way a change can be reviewed like any other.
2. Run `scripts\build-assets.ps1`, which draws the images in `assets/pets/<id>`.
3. Write its `manifest.json` there, with the five clips that the Mac needs. The tests check every pet that comes with PetNotch.
4. Say what it is like in `Strings.resx` and `Strings.es.resx`, as `Pet.<id>`. That way it is read in the language of the user, and its manifest needs no `description`.
5. Add its folder to `[InstallDelete]`, in `installer/PetNotch.iss`, so that an update replaces it completely.

Pets in the repository must be original and have the MIT license. Start from [Tango](../assets/pets/tango/manifest.json), which has the five clips and nothing else, or from [Nori](../assets/pets/nori/manifest.json), which has them all. The drawings of [Milo](../assets/pets/milo/manifest.json), [Coco](../assets/pets/coco/manifest.json) and [Pipo](../assets/pets/pipo/manifest.json) are in the folder `Art` of the Mac version: change them there, and copy the images here.
