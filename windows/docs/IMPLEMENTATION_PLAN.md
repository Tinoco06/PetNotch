# Implementation plan

The road to version 0.1.0, in phases that always leave something that builds and runs. The state of each one, with its evidence, is in [DEVELOPMENT_STATUS.md](DEVELOPMENT_STATUS.md).

## Rules of the plan

1. **Core first.** States, events, placement and animation are written and tested before the first window.
2. **One controller.** Nothing moves the island except `IslandCoordinator`.
3. **Events, not polling.** A module that needs a timer has to explain why.
4. **Nothing pretends.** A module without data has no card. No number is made up.
5. **A phase ends** when it builds without warnings, its tests pass, and it has been seen working on Windows, or it is written down that it has not.

## Phases

| Phase | Result | Depends on |
| --- | --- | --- |
| 0. Research | Analysis of the Mac version, equivalent interfaces of Windows, architecture, this plan | |
| 1. Foundations | Solution, dependency injection, window that does not take the focus, tray icon, settings on disk | 0 |
| 2. Island | State machine, scheduler, animation, compact view and panel, monitors and scales | 1 |
| 3. Sound, power, media | Volume, battery and media modules, over the real services of Windows | 2 |
| 4. Pets | Behavior, sprites at whole pixels, packs with validation, two pets of its own and the three of the Mac version | 2 |
| 5. Everyday tools | Timers, pomodoro, reminders, clock, calendar, performance, network, Bluetooth, quick actions | 2 |
| 6. Finish | Settings window, English and Spanish, keyboard and screen readers, shortcuts, full screen | 3, 4, 5 |
| 7. Distribution | Installer, portable package, scripts, workflows | 6 |
| 8. Validation | Tests, checks on Windows, measurements, code and security review | 7 |
| 9. Release candidate | Documentation, packages, notes of 0.1.0 | 8 |

## Risks, and what was done about them

| Risk | Answer |
| --- | --- |
| Transparent WPF windows are drawn by the processor | A window of fixed size, few elements, no blur, and no frames at rest. Measured in [PERFORMANCE.md](PERFORMANCE.md) |
| Taking the focus from a game or a text | `WS_EX_NOACTIVATE`, and tests that check the active window |
| Callbacks from threads of Windows | One base class, `StateSource<T>`, that brings everything to the UI thread |
| Full screen without touching other processes | Hooks out of context, which only listen |
| Pets made by strangers | Data only: a list of allowed names, limits on every size, everything validated in memory before it is written |
| Losing settings or reminders | Atomic writes. What cannot be read is set aside, never overwritten |
| Hardware that is not available to the developer | Services behind interfaces, with fakes; the interpretation of what Windows answers is separated and tested with recorded values. What was not tried on real hardware is listed |

## After 0.1.0

See [ROADMAP.md](../ROADMAP.md).
