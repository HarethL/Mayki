![Mayki](assets/readme-header.png)

<div align="center">

**We've all been that person with the open mic.**<br>
**And we've all heard: "Could you mute, please?"**<br>
**Mayki tells you before they do.**

It puts your mic on your screen: green is open, red is muted, in any meeting app.<br>
And when you give a great speech to nobody, it tells you that you are muted.

[Download](#install) · [العربية](README.ar.md) · [Report a problem](https://github.com/HarethL/Mayki/issues)

</div>

| | Status | Download |
|---|---|---|
| **Windows 10 and 11** | Beta | [`MaykiSetup.exe`](https://github.com/HarethL/Mayki/raw/main/downloads/MaykiSetup.exe)<br>[`Mayki-windows.zip`](https://github.com/HarethL/Mayki/raw/main/downloads/Mayki-windows.zip), no install |
| **Mac, macOS 14 or later** | Beta | [`Mayki-mac.zip`](https://github.com/HarethL/Mayki/raw/main/downloads/Mayki-mac.zip) |

> [!IMPORTANT]
> **This is a beta.** It has been tested with automated tests, in a simulated Windows and on GitHub's test Macs with a stand-in meeting app, not yet confirmed in a real Teams, Zoom or browser meeting. If the colour or the mute button is wrong for your app, please [open an issue](https://github.com/HarethL/Mayki/issues).

![Talking while muted: Mayki alerts you](docs/talking.png)

<sub>Pictures drawn by Mayki on a sample meeting.</sub>

| Mic open | Mic muted |
|---|---|
| ![Mic open](docs/open.png) | ![Mic muted](docs/muted.png) |

## What it does

- A coloured border and a small glass badge: green when the mic is open, red when it is muted, amber when Mayki can't tell. It never guesses.
- A mute button on the badge, and a keyboard shortcut (`Ctrl+Alt+Shift+M`, or `⌃⌥⇧M` on a Mac, changeable).
- An alert when you talk while muted.
- Hidden from screen sharing, so only you see it (Windows 10 version 2004 or later, and macOS 14; newer macOS lets sharing apps see it).
- Border size, badge position, colour-blind colours, several screens, and apps to ignore.
- 12 languages: Arabic, English, French, Spanish, German, Portuguese, Turkish, Russian, Urdu, Hindi, Indonesian and Chinese.

![The options page, light and dark](docs/options.png)

The first time it opens, Mayki shows you around in a few short steps. You can skip them, and open them again from the options.

![The first-run guide](docs/guide.png)

## Install

### Windows

1. [Download `MaykiSetup.exe`](https://github.com/HarethL/Mayki/raw/main/downloads/MaykiSetup.exe).
2. Run it. It installs for your account only and never asks for administrator rights.

**Without installing:** [download `Mayki-windows.zip`](https://github.com/HarethL/Mayki/raw/main/downloads/Mayki-windows.zip), choose **Extract All**, keep the folder somewhere permanent, and run `Mayki.exe`. It is the same program. It doesn't start with Windows until you turn that on in the options. To remove it, turn that off, quit Mayki, then delete the folder and `%APPDATA%\Mayki`.

**Neither Windows file is signed yet**, so Windows SmartScreen may warn about an unknown publisher. The SHA-256 of each file is in [`SHA256SUMS.txt`](downloads/SHA256SUMS.txt). On a computer managed by your company, unsigned programs may be blocked; that is your company's decision, so ask them.

### Mac

1. [Download `Mayki-mac.zip`](https://github.com/HarethL/Mayki/raw/main/downloads/Mayki-mac.zip) and open it. It runs on Apple silicon and Intel.
2. Keep `Mayki` in the `Applications` folder inside your home folder (make one if it isn't there). That needs no administrator.
3. Open it. **Mayki is not notarised by Apple yet**, so macOS stops the first opening. Go to System Settings, Privacy & Security, and press **Open Anyway**. macOS may ask for an administrator there. On a work Mac, ask your company first.

**What works without any permission:** Mayki sees which app uses the mic, and its mute button and shortcut mute the mic for the whole Mac. The badge stays amber until you mute with Mayki, because it can't see the mute button inside the app. If you quit Mayki, it gives the mic back.

**Optional:** turn on "Read the mute button of each app" in the options and give Mayki the Accessibility permission. Then it shows green and red for each app and presses the app's own button. Changing that permission needs an administrator. The talking alert needs this and the Microphone permission, and is off until you turn it on.

> [!NOTE]
> **You install Mayki at your own responsibility.** It is free and comes as is, without any warranty. The developer is not liable for any damage or loss that results from installing or using it. On a work computer, follow your employer's policy first.

Mayki needs .NET Framework 4.8, which comes with current versions of Windows 10 and 11.

## Privacy

**Mayki does not collect any data and does not send any.** It has no accounts, no analytics and no network code at all. The source is here, so anyone can check.

- **Your voice:** never recorded, stored or sent. On Windows, Mayki never opens the mic: for the talking alert it reads only the loudness level that Windows already measures. On a Mac the alert is off by default. If you turn it on, Mayki opens the mic only while you are muted in a call, keeps just the loudest number in memory, and drops the sound at once.
- **Meeting apps:** it reads the labels of buttons in the app that is using the mic, to find the mute button. On a Mac it does this only if you turn it on and give the Accessibility permission.
- **Your screen:** for the glass effect on Windows, Mayki copies the part of the screen behind the badge, blurs it and draws it. When you open one of its pages it copies the whole screen once for the same reason. These pictures stay in memory and are never saved or sent. On a Mac, macOS draws the glass and Mayki never reads the screen.
- **On your computer:** your settings, in `%APPDATA%\Mayki\settings.txt`, and the usual Windows entries for the installed program and for starting with Windows. Uninstalling removes them. On a Mac: your settings, in `~/Library/Preferences/io.github.harethl.mayki.plist`, and the login item if you turn it on.
- **Diagnostic report:** a text file in your temp folder, written only when you click "Save diagnostic report". It lists app names and the labels of mic buttons, which can include the name of someone in the meeting. It goes nowhere unless you share it, so read it first.

## How it works

Core Audio tells Mayki which app is capturing the mic. UI Automation, the Windows interface made for screen readers, reads the label of that app's mute button: a button that says "Unmute" means you are muted. The mute button in Mayki presses the app's own button, and only if its state is still the one you saw.

On a Mac, Core Audio tells Mayki which app is using the mic and whether the mic is muted for the whole Mac. The accessibility interface, if you allow it, reads and presses the app's mute button in the same careful way.

Limits you may meet:

- Apps that show no readable mute button stay amber.
- The talking alert works only in apps that keep the mic open while muted.
- With "Hide from screen sharing" off, or on Windows 10 before version 2004, the badge is almost solid instead of glass.

## Build

For a Mac, in the `mac` folder, with Xcode 26 or later: `./build.sh`. The checks run with `swift run Checks`. After changing the texts in the `windows` folder, run `python3 tools/texts.py`.

For Windows, in the `windows` folder. You need the .NET 10 SDK, and NSIS for the installer.

```
dotnet run --project tests
dotnet build src -c Release -f net48
makensis -DVERSION=0.8.0 -DEXE=../src/bin/Release/net48/Mayki.exe -DOUT=../MaykiSetup.exe installer/mayki.nsi
```

## Contributing

Reports from real meetings help most: which app, its language, and whether the colour and the button were right. The translations have not been checked by native speakers, so corrections are welcome. Interface texts are in [`windows/src/Texts.cs`](windows/src/Texts.cs) and mute labels in [`windows/src/MuteWords.cs`](windows/src/MuteWords.cs).

## Licence

[MIT](LICENSE) © 2026 Harith Alammash

Mayki is an independent project. It is not affiliated with Microsoft, Apple, Zoom or any other app it works with; their names belong to their owners.
