# Performance

PetNotch is open all day, so what matters most is what it uses while nothing happens. This is what was measured, how, and how to do it again. These are measurements of one computer, and not a promise for yours.

## The result

Version 0.1.0, on 24 December 2026, with the program as it is published. What has changed since then should not be noticed in these numbers: which window gets the keyboard when the panel closes, how large the island can be, and what is let go when the settings are closed.

| | Target | Measured | |
| --- | --- | --- | --- |
| Processor at rest | Below 0.5 % | 0.01 to 0.07 % | Met |
| Memory at rest | Below 100 MB, and better below 50 | 38 to 41 MB after it starts, 54 to 65 after the panel has been used | Met. The better one, only until the panel is used |
| Graphics card while it is hidden | Nothing | 0 % | Met |
| Movement | 60 frames per second | One every 15.7 ms, and 95 of every 100 in less than 19.1 ms | Met. About 2 of every 100 are late |
| Starting | Less than 2 seconds | 1 to 1.1 seconds, and 1.3 to 1.5 the first of several times. The very first time after its files are copied, 2 to 3 | Met, except that very first time |
| Memory with use | It does not grow | It goes up to about 66 MB in the first 50 times that the panel is opened, and [no more after 300](#does-memory-grow) | Met, as far as it has been measured |

The percentages are of the whole computer, as in Task Manager. Memory is the one that Task Manager shows, which is the part that no other program shares.

## Each situation

Three runs: two with 12 seconds in each situation, and one with three minutes.

| Situation | Processor | Graphics card | Memory |
| --- | ---: | ---: | ---: |
| At rest, with the clock and the pet | 0.02 to 0.07 % | 0.04 to 0.06 % | 38 to 41 MB |
| Opening and closing the panel without stopping | 0.9 to 2.0 % | 1.7 to 2.9 % | 56 to 65 MB |
| At rest again | 0.01 to 0.03 % | 0.04 to 0.07 % | 54 to 65 MB |
| Hidden | 0.02 to 0.03 % | 0 % | 27 to 28 MB |

"At rest" includes the pet, which moves from time to time. The panel answers in 0.13 to 0.15 seconds the first time it is opened, and in 7 to 11 thousandths of a second after that.

## Does memory grow?

At rest, no: in three minutes it was the same, or less.

With use, it goes up at first, because .NET does not clean until it is worth it. To see if it stops, the panel was opened and closed 300 times in a row, on a desktop of Windows that is not shown:

| Times opened | 1 | 10 | 25 | 50 | 100 | 150 | 200 | 300 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Memory, in MB | 60 | 60 | 65 | 66 | 66 | 52 | 63 | 64 |

The handles of Windows went down, from 1,073 to 1,032, and the drawing objects were always 71. With `-Seconds 900`, the script below does something similar on your own desktop, for an hour.

## The computer

A desktop computer with Windows 11 (build 26200), a processor of 8 cores and 16 threads, 32 GB of memory, a dedicated graphics card, and one monitor of 1920 × 1080 at 100 %. Somebody was using it: other programs took between 46 and 87 % of the processor during the measurements. When it is free, the times should be better.

## How it is measured

```powershell
scripts\publish.ps1                                      # the program, as it is published
scripts\benchmark.ps1                                    # three minutes
scripts\benchmark.ps1 -Seconds 180 -Starts 1 -SkipFrames # twelve minutes, to see if memory grows
```

The script opens copies of its own, with temporary settings, and writes the results in `artifacts\benchmark\results.json`. The island opens and closes at the top of the screen meanwhile, so it is better not to use the computer.

- **Starting** is the time from the moment the program is asked to run until its window can be seen. It starts five times: the first one is on its own, and the other number is the one in the middle.
- **Processor** is the time that the threads of the program have worked, divided by the time that passed and by the number of threads of the processor.
- **Graphics card** is the time that its busiest part has worked for the program.
- **Memory** is the private working set, at the end of each situation.
- **Movement** is measured inside the program by `FrameTimes`, with the same code and on the real screen, while the panel opens and closes ten times. A frame is late when it takes one and a half times what it should.

The numbers change from one run to the next, so repeat before you believe a difference. When you compare two versions, do it on the same computer and one after the other.

## Why it uses so little

- **Nothing asks all the time.** Windows says when something changes, and each clock has one alarm for the next moment that matters. Between them, the program sleeps.
- **No frames at rest.** The frame clock only exists while something moves.
- **The pet rests too.** It is drawn again only when its drawing changes, and its quiet animations stop after a while.
- **What nobody looks at is not measured.** The performance page only works while it is on the screen.
- **What is turned off costs nothing.** A module that is turned off stops listening to Windows.
- **It is compiled in advance,** so it does not have to do it each time it starts.

## What costs the most

- **Moving.** Windows does not move transparent windows of WPF by itself: the program draws each frame and hands it over. That is why the window has a fixed size, few elements, and no blur. With a limit of 30 frames per second, in **Settings**, **Performance**, it draws half as many. It does so by itself when the computer is saving energy.
- **Starting.** About 60 % of the time goes to WPF, which prepares the styles and creates the two windows. The rest is .NET, the settings, and asking Windows for the first time.
- **The first use of the panel.** From then on, the program keeps between 15 and 25 MB more.

## What has not been measured

- The battery of a laptop. What it uses at rest suggests that it is hard to notice, but nobody has measured it.
- A slow computer, a 4K monitor, several monitors, Windows 10, or ARM64.
- A whole day or a whole week of use. `EnduranceTests` uses everything many times and checks that no memory stays behind, but that is not the same.
