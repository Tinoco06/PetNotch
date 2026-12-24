# Roadmap

Where PetNotch for Windows is going. There are no dates, because it is made in free time. The order can change with what people tell us.

## To reach 1.0

Being trustworthy comes before doing more.

- **Try it where it has not been tried.** A laptop with its battery, two monitors with different scales, Windows 10, and ARM64. This is where help is worth the most: [QA_CHECKLIST.md](docs/QA_CHECKLIST.md).
- **Sign the packages,** so that Windows knows who made them. [RELEASING.md](docs/RELEASING.md#the-signature) has the options.
- **Install it with `winget`,** once they are signed.
- **Promise the formats.** The settings and the pet packs of 1.0 will work in every 1.x.

## After that

- **Alerts for tasks that end,** as the Mac version has: a command that a long build runs when it finishes, and the island says it.
- **More languages,** when somebody who speaks them wants to take care of them. [How to add one](CONTRIBUTING.md#languages).
- **More pets,** and an easier way to look at one while it is being drawn. Both versions already read the same format, so they could also share one folder of pets.
- **Appointments of the calendar,** for those who give permission.
- **A search in the settings.**
- **Languages that are written from right to left.**

## Being studied

These may never happen. Each one says what is missing.

- **Notifications of other programs.** Windows only offers them to applications that are installed as packages (MSIX), and with the permission of the user. It would mean another way of installing PetNotch. It will not be done in any other way.
- **Modules made by others.** They would need to run in a process of their own, to ask for permission for each thing that they read, and a way to know who made them. Until then, a new module is a pull request.
- **Updates that install themselves.** The packages have to be signed first, PetNotch has to check the signature, and the user has to say yes each time.

## What PetNotch will not do

- Collect data about how it is used, show advertising, or ask for an account.
- Need the internet, or administrator rights.
- Put code into other programs, change the files of Windows, or use parts of Windows that are not documented.
- Read what you type, what is on the screen, or the notification center.
- Run anything that comes with a pet pack or with the settings.
- Install something without asking.
- Copy the look of the products of another company.
