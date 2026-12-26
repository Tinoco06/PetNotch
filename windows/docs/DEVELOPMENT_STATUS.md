# Development status

Where PetNotch for Windows is, and how we know it. Written on 24 December 2026 for version 0.1.0, which has not been published yet.

Everything planned for 0.1.0 is written. It builds without warnings, its tests pass, and its packages install, update, and uninstall. But only its tests have run on more than one computer, and no person has gone through the [QA checklist](QA_CHECKLIST.md) by hand yet. What is missing needs other computers, or the owner of the repository. [What is next](#what-is-next) has the list.

## What the words mean

They are three different things, and none of them implies the next one.

- **Compiled:** it builds, and a warning is an error. That is true for everything here.
- **Tested:** automatic tests cover it. Some ask the real Windows, and others pretend what Windows would say.
- **Seen:** the program ran on the computer [described below](#platforms), with real data, and what its windows showed was checked. Scripts drove it, through the interface that screen readers use and through messages to its own windows, and photographed them.

## What has been checked

| Part | Tested with | Seen | Not seen yet |
| --- | --- | --- | --- |
| States, priorities, movement | Pretended time and events | Opening, closing, events, resting | A hand on a real mouse |
| Place and size | Eight pretended monitors, from 100 % to 300 %, one in portrait and one to the left of the main one, with the taskbar below and above | One monitor at 100 % | Other scales, several monitors, a monitor that is disconnected |
| Focus | The real Windows | The program in front stays in front while the island appears, changes, and hides | Inside a game. Returning the keyboard when the window that had it has closed |
| Full screen | The real Windows, and recorded cases | A full-screen window of our own hides it, and it comes back | Games, and the video of a browser |
| Volume | The real Windows | It follows the changes of another program | A change of output, such as connecting headphones |
| Media | The real Windows | Title, artist, album, cover and position of a real player. A silent player of our own obeyed pause, next, previous and position | Several players at once |
| Battery | What laptops answer, recorded | That a desktop computer says nothing about batteries | A laptop |
| Network | The real Windows | The name and the state of a real Wi-Fi network | Losing the connection |
| Bluetooth | The real Windows, and pretended devices | | A device that connects |
| Performance | The real Windows | Its memory is the one of Windows, and its processor is close to it | A laptop with two graphics cards |
| Timers and reminders | Pretended time | A stopwatch that goes on after a restart, a pomodoro that turns focus mode on | A whole day of use |
| Clock and calendar | Pretended time and regions | In Spanish, with the format of Windows | |
| Quick actions | A pretended launcher | Their buttons | What they open |
| Pets | Pretended time and chance | The five, in their three sizes, in pictures. Nori on the island | A walk of an hour |
| Pet packs | Packs made in memory, malicious ones included | A pack made by following [the guide](PET_PACKS.md) | Packs made by others |
| Settings | Every page in both languages, and every row | Every page | |
| Notification area | The real Windows | The icon, and its menu with the keyboard | *Windows Explorer* really starting again: only its message |
| Locking, sleeping, changes of the clock | The messages of Windows, sent by us | It hides after half a second, and comes back at once | A real night of sleep |
| Life of the program | `PetNotch.exe` itself | A second copy, a restart, closing in half a second | |
| Accessibility | Names, contrast, keyboard, contrast themes, text at 225 %, reduced motion | It is read and used through the interface of screen readers. Pictures in a contrast theme and at 225 % | *Narrator*, used by somebody who needs it |
| Installer | `scripts\test-installer.ps1` installs, updates and uninstalls for real | It installs without asking anything, in both languages, updates an open copy, and asks before going back to an older version | Windows 10, and the warning about a file that comes from the internet |
| Portable package | | It writes only in its own folder | |
| Looking for updates | Made-up answers of GitHub | | The real ones: there are no releases yet |
| Signing the packages | | | All of it: there is no certificate |
| Workflows of GitHub | Their format, against the schemas of GitHub Actions | *Windows CI* builds the program and runs its tests | *Windows release*, which has never run |

## Platforms

| Platform | State |
| --- | --- |
| Windows 11, x64 (build 26200). A desktop computer without a battery, with one monitor of 1920 × 1080 at 100 %, Wi-Fi and Bluetooth | Everything in *Seen* was seen here |
| Windows Server 2025, x64, on the computers of GitHub. They have a screen of 1024 × 768, and neither audio nor Bluetooth | The tests pass. Nobody has looked at the program there |
| Windows 11 on a laptop, or with several monitors | Should work. Only tested with pretended ones |
| Windows 10 22H2 | Should work. The compiler checks that nothing newer than its version 2004 is used without asking first, but it has never been opened there |
| ARM64 | `scripts\publish.ps1 -Architecture arm64` builds it. It has never been opened, so no package is published |

## Results of the tests

On 24 December 2026, with `scripts\test.ps1 -Configuration Release -Coverage`:

| Project of tests | Passed | Failed |
| --- | ---: | ---: |
| `PetNotch.Core.Tests` | 171 | 0 |
| `PetNotch.Pets.Tests` | 101 | 0 |
| `PetNotch.Modules.Tests` | 64 | 0 |
| `PetNotch.IntegrationTests` | 211 | 0 |

Another 7 [only run when you ask](TESTING.md#those-that-only-run-when-you-ask): two for the hardware, which passed the day before, one that measures, and four that draw the pictures. On the computers of GitHub two more are left out, because they need audio or Bluetooth.

| Project | Lines covered |
| --- | ---: |
| `PetNotch.App` | 92.4 % |
| `PetNotch.Core` | 99.0 % |
| `PetNotch.Infrastructure` | 97.2 % |
| `PetNotch.Modules` | 99.3 % |
| `PetNotch.Pets` | 99.1 % |
| `PetNotch.Platform.Windows` | 89.5 % |
| `PetNotch.Platform.Windows (devices)`, which [depends on the computer](TESTING.md#coverage) | 65.1 %, and 35.3 % on those of GitHub |
| `PetNotch.UI` | 96.6 % |

Also that day: `dotnet format` had nothing to change, and no dependency had a known vulnerability. Automatic reviewers read the code, for quality and for security, and what they found is fixed. Another person has not read it yet. How much it uses is in [PERFORMANCE.md](PERFORMANCE.md).

**A failure that nobody has explained.** That day, `Everything_that_happens_is_readable_and_fits("charging")` failed once. After asking for larger text, the window of the island still had its old size. It did not happen again in more than 4,000 repetitions, with the processor free and busy, nor in the complete runs that came later. Now the log says when Windows refuses to place a window, and the test says which size was asked for. If you see it, please open an issue with those lines.

## The phases of the plan

They are those of [IMPLEMENTATION_PLAN.md](IMPLEMENTATION_PLAN.md).

| Phase | State |
| --- | --- |
| 0. Research | Done |
| 1. Foundations | Done |
| 2. Island | Done |
| 3. Sound, power, media | Done. The battery has not been seen on a laptop |
| 4. Pets | Done |
| 5. Everyday tools | Done |
| 6. Finish | Done |
| 7. Distribution | Done, without a signature. *Windows release* waits for its first run |
| 8. Validation | Done on one computer. The checklist is waiting for a person |
| 9. Release candidate | The packages of 0.1.0 can be made with `scripts\package.ps1`. Publishing them is a decision of the owner |

## Known limitations

- **Windows warns about the installer,** because it is not signed. [How to check it](../README.md#installing-it), and [what a signature needs](RELEASING.md#the-signature).
- **It does not show the notifications of other programs.** Windows only gives them to applications that are installed as packages, and PetNotch does not take them in any other way.
- **The battery of a Bluetooth device** is only known when it is *Low Energy*. For the others, Windows does not document how to ask.
- **There are no keyboard shortcuts at first.** Any combination could belong to another program, so each person chooses.
- **It has two languages,** English and Spanish, and no layout for those that are written from right to left.
- **A pet with more than 24 rows** can look the same in two of its three sizes.

## Decisions

The ones about the code, with their reasons, are in [ARCHITECTURE.md](ARCHITECTURE.md#decisions). These are about the product:

| Decision | Why |
| --- | --- |
| It is called PetNotch, like the Mac version, and lives in `windows/` | They are the same project for the people who use it |
| Two programs instead of one shared code | Each one uses what its system does best. They share the idea and the format of the pets |
| Its versions are called `windows-v0.1.0` | Each version is published when it is ready, and PetNotch for Windows does not offer one of the Mac |
| The island does not imitate the one of Apple | It has its own shape, colors, line and character, and does not look like a product of another company |
| Nothing is sent anywhere, and updates are not looked for until somebody asks | Something that is always open has to be trusted. See [PRIVACY.md](PRIVACY.md) |

## What is next

1. **Go through the [QA checklist](QA_CHECKLIST.md):** on the same computer, on a laptop, with two monitors, and on Windows 10.
2. **Run *Windows release*** for the first time. The owner of the repository has to [prepare a few things once](RELEASING.md#once).
3. **Decide about the signature,** or publish without it and say so.
4. **Publish `windows-v0.1.0`,** following [RELEASING.md](RELEASING.md).
5. Then, the [roadmap](../ROADMAP.md).
