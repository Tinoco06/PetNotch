# Contributing

Thank you for being here. You do not need to know C# to help.

This is about the Windows version, which lives in the folder `windows` of the repository. Its commands are run from there. The Mac version is at the root, and is written in Swift.

| You can | How |
| --- | --- |
| Tell us what fails | [Open an issue](https://github.com/Tinoco06/PetNotch/issues/new/choose). [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) may solve it before |
| Try it on your computer | Laptops, several monitors, ARM64 and Windows 10 are what we have tried the least. Go through part of the [checklist](docs/QA_CHECKLIST.md) and tell us |
| Draw a pet | [PET_PACKS.md](docs/PET_PACKS.md). You need an image editor |
| Correct a text, or translate | [Languages](#languages), below |
| Add a feature | [MODULES.md](docs/MODULES.md), with an example from beginning to end |
| Fix something | [ONBOARDING.md](docs/ONBOARDING.md) takes you from nothing to your first change in an hour |

For something large, open an issue first. It is sad to say no to work that is already done. [ROADMAP.md](ROADMAP.md) says where PetNotch is going, and what it will not do.

## A change, from beginning to end

1. Make a branch from `main`. One change for each pull request, and only for one of the two versions.
2. Write a test that fails without your change. [TESTING.md](docs/TESTING.md) shows how.
3. Write the change.
4. Check it as GitHub will do:

   ```powershell
   dotnet format --verify-no-changes
   scripts\test.ps1 -Coverage
   ```

5. Look at it on Windows, with `scripts\run.ps1`. Tests do not know if something is ugly.
6. If users will notice it, say so in *Unreleased*, in [CHANGELOG.md](CHANGELOG.md).
7. Open the pull request, and say what you checked and what you could not.

Commits begin with their type, as in `feat: show the next reminder` or `fix: keep the pet on its line at 175 %`. The types are `feat`, `fix`, `refactor`, `docs`, `test`, `chore`, `perf` and `ci`.

## The code

The best guide is the code beside yours. The build and `dotnet format` take care of the style, and these are the ideas behind it:

- **Little code, and clear.** Prefer deleting to adding. No layers, options, or abstractions for something that may be needed one day.
- **Decisions apart from Windows.** What to show is decided in `Core`, `Modules` and `Pets`, which do not know Windows. That is why it can be tested.
- **State does not change: it is replaced.** Records for what is known, functions for what is decided.
- **Nothing runs while nothing happens.** No polling. A timer needs a reason.
- **What you take, you give back.** Every subscription, handle, and event ends when the module stops.
- **Errors are not hidden.** Catch the one that you expect, and say why. Let the others out: they are written down in one place.
- **Comments say why,** when the code cannot. They do not repeat what it does.
- **A new dependency is the last option.** Its license has to allow it, and [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) has to mention it.

What users see has a few rules too. It never takes the focus. It works with the keyboard and with a screen reader. It is readable in every theme, and with the largest text. It does not make up a value that it does not have.

## Languages

All the words are in `src/PetNotch.Core/Localization`: `Strings.resx` in English, and `Strings.es.resx` in Spanish. To add a language:

1. Copy `Strings.resx` with the code of the language, such as `Strings.fr.resx`, and translate the values. `{0}` marks a place for a value: it has to be there too.
2. Add the code to `Languages`, in `LocalizationService.cs`, and to `SatelliteResourceLanguages`, in `Directory.Build.props`.
3. Run the tests. They find what is missing, and the texts that do not fit on the island.

Write as you would speak to a person. Short, without exclamation marks, and without blaming them.

## License

What you contribute is published under the [MIT License](LICENSE) of the project. Send only what is yours, or what its author lets you share that way. Say where it comes from if it is not yours.

By taking part, you accept the [code of conduct](CODE_OF_CONDUCT.md).
