# Security

## Reporting a vulnerability

Please do not open an issue: everybody would know about it before it is fixed.

[Report it in private](https://github.com/Tinoco06/PetNotch/security/advisories/new), and say that it is about the Windows version. Only you and the maintainers can read it. If that page is not available, open an issue that only says that you want to report something in private, without any detail.

Tell us:

- What someone could do with it, and what they would need first.
- The steps, or a file that shows it.
- The version of PetNotch, and the one of Windows.

We answer as soon as we can. PetNotch is made by volunteers, so it may take some days. We will tell you what we find and when we expect to fix it, and we will mention you in the notes of the release if you want.

## Supported versions

This is about the Windows version. Only the latest one receives fixes. PetNotch does not update itself: see **Settings**, **About** to know if there is a new one.

## What PetNotch trusts

It runs with the permissions of the user, never asks for more, and works without the internet. This is what reaches it from outside, and what it does with each thing:

| From outside | What PetNotch does | Where |
| --- | --- | --- |
| **A pet pack,** made by a stranger | It only accepts a manifest and images, with names from a short list of allowed characters. A path or a folder rejects the pack, so nothing can be written out of its place. The sizes are limited, and measured while the file is decompressed instead of believing what it says. Everything is checked in memory before anything is written. There is no way to include code | `PetLibrary`, `PetPackReader` |
| **Its own files,** which any program of the user can change | Values out of range are corrected, and what is not understood is set aside. A quick action can only open a program or a shortcut that is already on a disk of the computer. PetNotch adds no arguments: it is the same as a double click | `SettingsFile`, `SettingsNormalizer`, `Launcher` |
| **The answer of GitHub,** when the user looks for updates | It only travels over HTTPS, with a limit of size and time. It is shown as text. The only link that it can give has to be a page of `github.com`, and opens in the browser. Nothing is downloaded or run | `GitHubUpdateService` |
| **Other programs of the user** | They can ask PetNotch for two things: to open its settings, or to close. Only those of the same user can ask, and the message is one byte | `SingleInstance` |
| **What players and devices say,** such as titles, covers, and names | It is shown as text. A cover has a limit of size, and one that is not an image is ignored | `PlayerSession`, `ArtworkConverter` |

## What PetNotch does not do

- It does not put code into other processes, install drivers, or change the files of Windows. To know if something is in full screen, it looks at the active window from outside.
- It does not listen to the keyboard. Its shortcuts are registered in Windows, which only tells it about them.
- It does not load libraries of others. There are no plug-ins, and [MODULES.md](docs/MODULES.md#why-there-are-no-plug-ins) says why.
- It does not download or run anything.

[PRIVACY.md](docs/PRIVACY.md) says what it reads and what it keeps.

## Good to know

- **The packages are not signed yet.** Download them only from the releases of this repository, and compare them with `SHA256SUMS.txt`. [How to do it](docs/TROUBLESHOOTING.md#windows-says-that-it-protected-your-pc).
- **Someone who can already run programs as you can do what you can,** PetNotch included. Changing its files to make it do something that they could do themselves is not a vulnerability. Making it do more than they could, or reaching it from outside the computer, is.

## For those who change the code

Changes in anything of the table above need a test with something malicious, and a second pair of eyes. There are examples in `PetPackTests`, `SettingsTests` and `UpdateTests`. Certificates, passwords and keys never go into the repository.
