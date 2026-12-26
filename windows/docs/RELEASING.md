# Releasing

For the people who publish PetNotch for Windows. A tag prepares a draft with everything in it. Nothing reaches the users until a person has tried it and publishes it by hand.

The Mac version is in the same repository and has its own numbers. That is why the tags of this one begin with `windows-v`, and PetNotch for Windows only looks at those when it looks for a new version.

## Every time

1. **Check it.** The workflow *Windows CI* is green on `main`. Start the workflow *Windows release* by hand: without a tag it makes the packages and stops there. Download them, and go through [QA_CHECKLIST.md](QA_CHECKLIST.md) with them.
2. **Write what changes.** In [CHANGELOG.md](../CHANGELOG.md), turn *Unreleased* into the section of the version, such as `## [0.2.0] - 2027-02-01`. It becomes the notes of the release, so write it for users. `scripts\release-notes.ps1 -Version 0.2.0` shows how it will look.
3. **Set the version.** `VersionPrefix`, in `Directory.Build.props`. The packages take theirs from the tag, and this is the one of the builds that people make on their computers.
4. **Make the tag,** once the change is in `main`:

   ```powershell
   git tag windows-v0.2.0
   git push origin windows-v0.2.0
   ```

5. **Try the draft.** The workflow tests the program, makes the packages, installs, updates and uninstalls them, and leaves a draft in *Releases*. Download the files from there and not from anywhere else. Compare them with `SHA256SUMS.txt`, install them over the previous version, and open the portable one.
6. **Publish it.** Until this moment you can still delete the draft and the tag. After the first version, remove from [README.md](../README.md#installing-it) the line that says that it is not published yet.
7. **Tell the website.** The button of [petnotch.site/windows](https://petnotch.site/windows/) downloads one version, the one that `version` says in `src/texts/links.ts` of [petnotch-web](https://github.com/Tinoco06/petnotch-web). Change it after publishing, never before: until then there is nothing to download.

### Versions

`MAJOR.MINOR.PATCH`, as in [Semantic Versioning](https://semver.org). A patch only fixes. A minor version adds. Before 1.0.0, a minor version may also change something that existed, and the changelog says so.

A version with a suffix, such as `windows-v0.2.0-beta.1`, is marked as a test version. PetNotch only mentions it to those who turned on **Include test versions**.

### If it goes wrong

Never change the files of a version that is already published: the checksums would no longer be true for those who saved them. Fix it, and publish the next patch. If it does harm, mark the release as a test version in the meantime, and PetNotch stops offering it. It never updates itself, so nobody receives a bad version without asking for it.

## Once

Only the owner of the repository can do this:

| What | Where in the settings of GitHub |
| --- | --- |
| Turn on private reports of vulnerabilities, which [SECURITY.md](../SECURITY.md) asks people to use | Security, **Private vulnerability reporting** |
| Say how to write to the maintainers in private, which the [code of conduct](../CODE_OF_CONDUCT.md) promises | Public profile, of each one |
| Require a review to change `main` | Rules, for branches |
| Let only maintainers create tags `windows-v*` | Rules, for tags |
| Create the label `windows`, which the forms of the Windows version put on their issues | Issues, **Labels** |
| Create the environment `windows-release`, for the branch `main` and the tags `windows-v*`, with someone who has to approve it | Environments |

*Windows CI* only runs when something in the folder `windows` changes. Do not make it a required check: GitHub would wait for it forever in the changes of the Mac version.

Builds made by GitHub know the address of their repository, so those of a fork look for updates in its own releases. The links that the installer shows are written in `installer/PetNotch.iss`.

## The signature

**The packages are not signed yet.** Windows warns about them, and [TROUBLESHOOTING.md](TROUBLESHOOTING.md) tells people what to do. Do not say anywhere that they are signed until they are.

`package.ps1` signs `PetNotch.exe`, its libraries, and the installer when it finds a certificate in these variables. In GitHub they are two secrets of the environment `windows-release`, which only the job that makes the packages can read:

| Variable | What it has |
| --- | --- |
| `PETNOTCH_CERTIFICATE` | A `.pfx` file, in base 64 |
| `PETNOTCH_CERTIFICATE_PASSWORD` | Its password |

That way has never been tried with a real certificate, and it only works for one that you can export. [Since June 2023](https://cabforum.org/working-groups/code-signing/requirements/), public authorities have to keep the keys in special hardware, so they no longer give a `.pfx`. For a new certificate, look at these services, which sign from a workflow:

- [SignPath Foundation](https://signpath.org/terms) signs open source projects for free, if they meet its conditions. It appears as the publisher.
- [Azure Artifact Signing](https://learn.microsoft.com/azure/artifact-signing/) is a paid service of Microsoft, for organizations and people of some countries.

With either of them, replace what `Add-Signature` does in `package.ps1`. The program has to be signed before it goes into the installer, and the installer after. To sign the uninstaller too, give Inno Setup the command that signs, with its directive `SignTool`.

Never put a certificate or a password in the repository. `.gitignore` leaves out `.pfx` and `.p12` files, but do not count on it.

## What protects the packages

- The actions of the workflows are pinned to a commit, the packages of NuGet to their lock files, and .NET to the version of `global.json`.
- The certificate is only on a computer where nothing but the packaging runs. The tests, the dependencies, and PetNotch itself run on others.
- Only one job can write in the repository. It runs nothing from it, and only creates a draft.
- The workflow that makes the packages does not use the cache of the others.

## ARM64

`scripts\package.ps1 -Architecture arm64` makes the packages, and nobody has run them on a real computer. Do not publish them until someone goes through the checklist on one.
