![Mayki](assets/readme-header.png)

<div align="center">

**We've all been that person with the open mic.**<br>
**And we've all heard: "Could you mute, please?"**<br>
**Mayki tells you before they do.**

It puts your mic on your screen: green is open, red is muted, in any meeting app.<br>
And when you give a great speech to nobody, it tells you that you are muted.

[Download](https://github.com/HarethL/Mayki/releases) · [العربية](README.ar.md) · [Report a problem](https://github.com/HarethL/Mayki/issues)

</div>

| | Status | Download |
|---|---|---|
| **Windows 10 and 11** | Beta | [`MaykiSetup.exe`](https://github.com/HarethL/Mayki/releases/download/v0.8.0/MaykiSetup.exe) |
| **Mac** | In progress | Not yet |

> [!IMPORTANT]
> **This is a beta.** It has been tested with automated tests and in a simulated Windows, not yet confirmed in a real Teams, Zoom or browser meeting. If the colour or the mute button is wrong for your app, please [open an issue](https://github.com/HarethL/Mayki/issues).

![Talking while muted: Mayki alerts you](docs/talking.png)

<sub>Pictures drawn by Mayki on a sample meeting.</sub>

| Mic open | Mic muted |
|---|---|
| ![Mic open](docs/open.png) | ![Mic muted](docs/muted.png) |

## What it does

- A coloured border and a small glass badge: green when the mic is open, red when it is muted, amber when Mayki can't tell. It never guesses.
- A mute button on the badge, and a keyboard shortcut (`Ctrl+Alt+Shift+M`, changeable).
- An alert when you talk while muted.
- Hidden from screen sharing, so only you see it (Windows 10 version 2004 or later).
- Border size, badge position, colour-blind colours, several screens, and apps to ignore.
- 12 languages: Arabic, English, French, Spanish, German, Portuguese, Turkish, Russian, Urdu, Hindi, Indonesian and Chinese.

![The options page, light and dark](docs/options.png)

The first time it opens, Mayki shows you around in four short steps. You can skip them, and open them again from the options.

![The first-run guide](docs/guide.png)

## Install

1. [Download `MaykiSetup.exe`](https://github.com/HarethL/Mayki/releases/download/v0.8.0/MaykiSetup.exe).
2. Run it. It installs for your account only and never asks for administrator rights.

**The installer is not signed yet**, so Windows SmartScreen may warn about an unknown publisher. The SHA-256 of each file is in its release notes. On a computer managed by your company, unsigned programs may be blocked; that is your company's decision, so ask them.

> [!NOTE]
> **You install Mayki at your own responsibility.** It is free and comes as is, without any warranty. The developer is not liable for any damage or loss that results from installing or using it. On a work computer, follow your employer's policy first.

Mayki needs .NET Framework 4.8, which comes with current versions of Windows 10 and 11.

## Privacy

**Mayki does not collect any data and does not send any.** It has no accounts, no analytics and no network code at all. The source is here, so anyone can check.

- **Your voice:** never recorded, stored or sent. On Windows, Mayki never opens the mic: for the talking alert it reads only the loudness level that Windows already measures.
- **Meeting apps:** it reads the labels of buttons in the app that is using the mic, to find the mute button.
- **Your screen:** for the glass effect on Windows, Mayki copies the part of the screen behind the badge, blurs it and draws it. When you open one of its pages it copies the whole screen once for the same reason. These pictures stay in memory and are never saved or sent.
- **On your computer:** your settings, in `%APPDATA%\Mayki\settings.txt`, and the usual Windows entries for the installed program and for starting with Windows. Uninstalling removes them.
- **Diagnostic report:** a text file in your temp folder, written only when you click "Save diagnostic report". It lists app names and the labels of mic buttons, which can include the name of someone in the meeting. It goes nowhere unless you share it, so read it first.

## How it works

Core Audio tells Mayki which app is capturing the mic. UI Automation, the Windows interface made for screen readers, reads the label of that app's mute button: a button that says "Unmute" means you are muted. The mute button in Mayki presses the app's own button, and only if its state is still the one you saw.

Limits you may meet:

- Apps that show no readable mute button stay amber.
- The talking alert works only in apps that keep the mic open while muted.
- With "Hide from screen sharing" off, or on Windows 10 before version 2004, the badge is almost solid instead of glass.

## Build

In the `windows` folder. You need the .NET 10 SDK, and NSIS for the installer.

```
dotnet run --project tests
dotnet build src -c Release -f net48
makensis -DVERSION=0.8.0 -DEXE=../src/bin/Release/net48/Mayki.exe -DOUT=../MaykiSetup.exe installer/mayki.nsi
```

## Contributing

Reports from real meetings help most: which app, its language, and whether the colour and the button were right. The translations have not been checked by native speakers, so corrections are welcome. Interface texts are in [`windows/src/Texts.cs`](windows/src/Texts.cs) and mute labels in [`windows/src/MuteWords.cs`](windows/src/MuteWords.cs).

## Licence

[MIT](LICENSE) © 2026 Harith Alammash

Mayki is an independent project. It is not affiliated with Microsoft, Zoom or any other app it works with; their names belong to their owners.
