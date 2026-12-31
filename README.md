# Glowdial

Change the brightness of every display from the Mac menu bar.

**Privacy first:** no permissions and no data collection. It goes online only for updates, and only if you want.

## Two versions

| | Glowdial | Glowdial Lite |
| --- | --- | --- |
| **Where to get it** | GitHub | Mac App Store (planned) |
| **Built-in and Apple displays** | Changes the backlight | Makes the picture darker |
| **Monitors with DDC/CI turned on in their own menu** | Changes the backlight | Makes the picture darker |
| **All other displays** | Makes the picture darker | Makes the picture darker |
| **Updates** | From GitHub, inside the app | From the Mac App Store |

**Why two?** The Mac App Store allows only functions that Apple documents, and macOS has none that change the backlight. Glowdial uses undocumented ones, and Glowdial Lite leaves them out. When macOS gets a public way, [Glowdial Lite goes away](https://github.com/lelledev/glowdial/issues/2).

Use only one of them at a time, because both change the same displays.

## Screenshots

### Glowdial

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/menu-dark.webp">
  <img src=".github/images/menu-light.webp" width="480" alt="The Glowdial menu, open under the menu bar, with a slider for each of two displays">
</picture>

<details>
<summary>Settings</summary>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/settings-dark.webp">
  <img src=".github/images/settings-light.webp" width="356" alt="The settings of Glowdial, a page in the same menu">
</picture>

</details>

### Glowdial Lite

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/menu-lite-dark.webp">
  <img src=".github/images/menu-lite-light.webp" width="480" alt="The Glowdial Lite menu, open under the menu bar, with a slider for each of two displays">
</picture>

<details>
<summary>Settings</summary>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/images/settings-lite-dark.webp">
  <img src=".github/images/settings-lite-light.webp" width="356" alt="The settings of Glowdial Lite, which leave out extra dimming">
</picture>

</details>

## Features

| Feature | What it does |
| --- | --- |
| **Sliders** | One for each display, or one that gives all displays the same brightness. |
| **Brightness keys** ¹ | Work on external monitors too, and show the new brightness in a pop-up. |
| **Shortcuts** | ⌃⌥⌘↑ and ⌃⌥⌘↓, or keys that you choose. |
| **One or all displays** | Keys and shortcuts change the display with the pointer, or all displays together. |
| **Day and night** \* | A brightness for light mode and one for dark mode. |
| **Matching** \* | Makes the same percentage look equally bright on every display. |
| **Extra dimming** \* ² | Makes monitors darker than their own lowest brightness. |
| **Display names** | Your own name for each display. |
| **Display list** | Shows which display is main, extended or a mirror. You can turn off the ones that Glowdial should leave alone. |
| **Automatic detection** | Finds displays when they connect or wake up. **Detect Displays** searches again. |
| **Automation** | Sets brightness from Shortcuts, Spotlight and Siri. |
| **Updates** ² | Glowdial asks if it can look for a new version every day. You can also check yourself in the settings. It installs nothing until you click. |
| **Clean quit** | When you quit, each display goes back to how it was before. |
| **Light and dark icon** | The app icon has a light and a dark version. To switch it with light and dark mode, open Appearance in System Settings and set **Icon & widget style** to **Dark**, then **Auto**. |

\* Off until you turn it on in the settings.<br>
¹ In Glowdial Lite, only while no built-in or Apple display is connected. macOS needs the keys for those.<br>
² Not in Glowdial Lite.

Glowdial lives only in the menu bar, opens at login if you want, follows light and dark mode, and speaks American and British English.

## Minimum requirements

- macOS 27.3
- A Mac with Apple silicon

## Install

There is no download yet, so [build the app](#build) first.

1. Move Glowdial to the Applications folder.
2. Open it.
3. To have it open by itself, turn on **Open at login** in the settings.

## Using the settings

| To do this | Do that |
| --- | --- |
| **Change brightness by day and night** | Turn on **Follow light and dark mode** and set two levels for each display. To switch by time of day, set Appearance to Auto in System Settings. |
| **Rename a display** | Click the pencil next to it. Leave the name empty to get the model name back. |
| **Make displays look equally bright** | Turn on **Match how bright displays look**. With the **100%** slider, lower the brighter display until both look the same. With the **0%** slider, raise the darker one. |
| **Go darker than 0%** | Turn on **Allow extra dimming** and move the slider below 0%, to the moon. |

Good to know:

- **Matching** is done by eye. A matched display stays between its own 0% and 100%, except with extra dimming.
- **Extra dimming** darkens the picture and not the backlight, so colors lose contrast. It works only on monitors with DDC/CI.

## Privacy

- No accounts, analytics or ads.
- No internet connection, except for [updates](#updates) of Glowdial. Glowdial Lite never goes online.
- No permissions: no Accessibility, Input Monitoring, Screen Recording or location.
- No access to your files.

This is everything Glowdial uses, and why. Glowdial Lite doesn't use the ones marked with †.

| What | Why |
| --- | --- |
| Control channel of external monitors † | To read and change their backlight |
| macOS brightness service † | To change the backlight of built-in and Apple displays |
| Color tables of displays | To make the picture darker, for extra dimming and displays without DDC/CI |
| Name of the Mac's chip | To know if color tables work on this Mac |
| Name and model of displays | To show the name and to control the right monitor |
| Serial number of displays † | To tell two monitors of the same model apart |
| Main, extended or mirror | To show it next to the display |
| Brightness keys and your two shortcuts | To work while you use another app. Glowdial can't see anything else that you type there. |
| Position of the pointer | To change the display that you're working on |
| Light or dark mode | To change brightness by day and night |
| Login item | To open at login, only if you turn it on. macOS may show a notice. |
| Internet connection † | To find and download updates |

Both apps run in the App Sandbox. Glowdial Lite has no exceptions to it. Glowdial has these:

| Exception | What it's for |
| --- | --- |
| `DCPAVServiceProxyUserClient` | The control channel |
| `com.apple.backlightd` | The brightness service |
| `dev.lelle.glowdial-spks` and `-spki` | To talk to the installer of updates |

The links in the settings open in your browser.

### Updates

Glowdial looks for updates only if you allow it, or when you click **Check for Updates…**.

- It connects only to GitHub, where the releases are.
- GitHub sees what every website sees, such as your IP address and language, and the versions of Glowdial and Sparkle. Nothing else is sent.
- [Sparkle](https://sparkle-project.org), which is open source, does the download and the installation in separate processes. The sandbox still blocks Glowdial itself from the internet.
- Glowdial installs an update only if it's signed with Glowdial's own key.

### What stays on your Mac

Glowdial saves these things, only on your Mac:

- Your settings and shortcuts
- Brightness levels and names, with an identifier for each display
- For updates †: if it can look for them, when it last did, and a version that you skipped

When you quit, your displays get their earlier brightness back, and Glowdial deletes its record of it. Your settings stay. When you log out or restart the Mac, the brightness stays as it is.

## Known issues

| Issue | Why | What to do |
| --- | --- | --- |
| **A USB-C monitor stops getting brighter partway**, for example at 25% | Most likely, the monitor gets too little power. | Use another power source: a charger in its second USB-C port, or a USB-C port that gives more power. |
| **A darker picture also darkens screenshots, but not the pointer**, on Macs with M5 Pro or M5 Max and on MacBook Neo | There, macOS [ignores darker color tables](https://developer.apple.com/forums/thread/819331), so a see-through black window covers the display instead. | Set the display to 100% before you take a screenshot. |
| **Glowdial doesn't work at the login screen** | It can open only after you log in. Working there would take a helper installed with an administrator password. | Nothing. Monitors with DDC/CI usually keep their brightness. Other dimming comes back when Glowdial opens. |

## Issues and ideas

1. Check the [known issues](#known-issues) and the [existing issues](https://github.com/lelledev/glowdial/issues?q=is%3Aissue).
2. [Open a new issue](https://github.com/lelledev/glowdial/issues/new/choose) and choose **Bug report** or **Idea**. You need a free GitHub account.
3. For a bug, have the name and number of your version, the macOS version, your Mac and the display's model ready.

Issues are public, so leave out anything private, such as a serial number.

No GitHub account? [Contact support](https://glowdial.lelle.dev/#support), and say whether you use Glowdial or Glowdial Lite.

**No pull requests, please.** Glowdial doesn't accept them from outside the project. Open an issue instead, even if you already know the fix.

## Build

1. Open `Glowdial.xcodeproj` in Xcode 27.3.
2. Choose the **Glowdial** or **Glowdial Lite** scheme.
3. Press Run.

To run the tests:

```sh
swift test --package-path Packages/DisplayControl
```

Good to know:

- **Shortcuts, Spotlight and Siri** may not work until you choose a team in Signing & Capabilities.
- **Undocumented system functions:** macOS has no public way to change display brightness, so Glowdial uses system functions that Apple doesn't document. If one is missing, it makes the picture darker instead. They are all in `HardwareControl`, which Glowdial Lite doesn't contain.

## Credits

| Role | Who |
| --- | --- |
| COP (Chief of Prompts) | [Lelle](https://github.com/lelledev) |
| Code | AI |

| Open source project | License | Why it's here |
| --- | --- | --- |
| [MonitorControl](https://github.com/MonitorControl/MonitorControl) | MIT | Showed how to control monitors on Apple silicon |
| [Sparkle](https://github.com/sparkle-project/Sparkle) | [MIT and others](Glowdial/Licenses/Sparkle.txt) | Updates Glowdial. Not in Glowdial Lite. |
| [Swift](https://github.com/swiftlang/swift) | Apache 2.0 | The language that Glowdial is written in |

## License

[MIT](LICENSE)
