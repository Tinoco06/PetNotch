# Reference analysis

PetNotch began on the Mac. [That version](../../README.md), written in Swift by Tinoco06, draws an island around the notch of a MacBook and puts a pixel-art pet beside it. This one started from a question: what would it be if it had been designed for Windows? This document says what was studied, what was kept as an idea, and what was done differently.

- **What was studied:** the commit `4e7bb1e`, of 23 December 2026, with about 4,250 lines of sources and 3,400 of tests. Its version 1.0.0 came some hours later. It added a timer and alerts for tasks that end, and removed the volume.
- **What they share:** the name, the idea, and the format of the pets, so that one that is drawn for either of them works in both. They share no code.

## How the Mac version is built

| Part | How it works |
| --- | --- |
| Pure logic | `IslandCore` and `PetCore` are Swift packages without AppKit: value types that receive the time and return a state. Tests check that they stay pure. |
| Window | Two transparent `NSPanel`s with `.nonactivatingPanel`, above the menu bar: one for the island, one for the pet. |
| States | `hidden`, `idle`, `compact`, `peek`, `expanded`. Each state has a deadline instead of a running timer, with 250 and 300 ms of patience for the pointer. |
| Events | `ActivityArbiter`: critical over transient over ongoing. The latest one wins, and the same id renews instead of repeating. |
| Position | `NotchGeometry` finds the notch in the safe area of `NSScreen`. Without a notch there is no island. |
| Modules | Volume (Core Audio listeners) and battery (IOKit power sources). `ModuleRegistry` contains the failure of each one. |
| Animation | SwiftUI for the island; Core Animation layers for the pet, so the system animates without waking up the application. |
| Pet | A state machine with a seeded random generator, a zone where it can walk, and packs with `manifest.json` and strips of frames generated from text. |
| Visibility | Window occlusion, the active space, and the display going to sleep pause everything. |
| Settings | `UserDefaults` and a SwiftUI window. |

## Ideas that were kept

- **Deterministic logic apart from the system.** The state machine, the scheduler, the pet and the layout are plain C# that receives the time. That is why they can be tested without a window.
- **Deadlines instead of polling.** One alarm per owner, set for the next moment something changes. If nothing is due, nothing runs.
- **Same id, same event.** Repeating an event updates it.
- **Modules that fail alone.**
- **Data-only pets,** with frames that are drawn as text in the repository and compiled to PNG.
- **A pet that costs nothing while it rests.**

## What is different, and why

| The Mac version | This one | Reason |
| --- | --- | --- |
| The island grows out of the notch | The island floats, and can go to any place at the top or bottom of any monitor | Windows computers have no notch |
| Appears only with a notch | Every monitor, from 720p to ultrawide, with mixed scales | Windows has no reference screen |
| Five states | Ten, with minimized, temporary and persistent events, full screen, and transitions as a state of its own | More kinds of things to show, and interrupted animations must be recoverable |
| Three classes of events | Four priorities, a queue with freshness and expiry, and the user can change the priority and duration of each module | Ten modules compete for the same place |
| Two modules | Ten: media, volume, battery, network, Bluetooth, timers, reminders, clock and calendar, performance, quick actions | Useful without the pet |
| The pet lives in its own window | The pet lives on the *tide line*, the waterline drawn at the foot of the island, and dives under it to leave | One window less, and an identity of its own |
| Core Animation renders by itself | One frame clock that only exists while something moves | WPF has no equivalent for layered windows. See [WINDOWS_API_MAPPING.md](WINDOWS_API_MAPPING.md) |
| Settings in `UserDefaults` | A versioned JSON file with atomic writes and rescue of damaged copies | There is no equivalent service in Windows, and a file can be moved, read and repaired |
| Pets are part of the application | Pets can also be imported from a file | It needs a validator, because the file comes from a stranger |

## Why there is no shared code

Swift and C# cannot call each other without a layer that would be larger than what it saves. Translating was not worth it either: the pure logic is small, and what an island needs without a notch, with several monitors and with ten modules is different enough that it would have had to be rewritten.
