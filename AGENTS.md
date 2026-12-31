# Working on Glowdial

The README is the public description of the app, so it must match the code on `main`. Update it in the same pull request as the code:

- **Features:** when a change adds, removes or alters something that people can see or do. Say so when Glowdial Lite differs.
- **Screenshots:** when the menu or the settings look different. They're in `.github/images`: both apps, light and dark, at 2x, with made-up display names.
- **Privacy:** when a change touches an entitlement, or what the app reads, saves or sends. List each item with the reason it's needed. Glowdial asks for no permissions, and goes online only for updates, after the person allows it. Glowdial Lite never does.
- **Minimum requirements:** when the deployment target or the supported hardware changes.
- **Issues and ideas:** when the issue forms in `.github/ISSUE_TEMPLATE` change. Update the forms when the text in Settings that they quote changes.
- **Credits:** when a change adds or removes open source software, with its license.

List only what is in the code, not what is planned. Keep the README short and easy to read: prefer a table row or a list item to a paragraph.

Known issues are [issues on GitHub](https://github.com/lelledev/glowdial/issues), not in the README. Open one when a new problem is found, and close it when a change fixes it.

## Two versions

The project has two apps, built from the same `Glowdial` folder: Glowdial, and Glowdial Lite for the Mac App Store. The README says why.

- Glowdial Lite can use only public APIs. Anything that Apple doesn't document belongs in the package's `HardwareControl`, which only Glowdial links.
- Glowdial updates itself with [Sparkle](https://sparkle-project.org). Glowdial Lite can't contain it, so `SparkleUpdater.swift` belongs only to the Glowdial target.
- The `LITE` flag belongs only in `Glowdial/Model/Edition.swift`. Other code asks `Edition`.
- Each app has its own entitlements file. Glowdial Lite has no sandbox exceptions.
- Build both after each change. The workflow also checks that Glowdial Lite has no undocumented functions and no Sparkle.

## Releases

Both apps share Glowdial's own version numbers, not those of macOS: 1.0.1 for fixes, 1.1 for new features, 2.0 for big changes. The first release is 1.0.

1. Set `MARKETING_VERSION` to the new version for both apps, and merge that. App Store Connect needs a higher version each time.
2. Lelle pushes a tag with that version to `main`, such as `v1.0`, and approves the Production environment.
3. The Release workflow publishes both apps on GitHub and uploads Glowdial Lite to App Store Connect. Lelle submits it for review there.

Each release on GitHub also has `appcast.xml`, where Glowdial finds its updates. The workflow signs the update with `SPARKLE_PRIVATE_KEY`, a secret of the Production environment. The public half is `SUPublicEDKey` in `Glowdial-Info.plist`. Don't change it: apps that people already have accept only updates from that key.

Never push a version tag yourself.

## Languages

The text is in two String Catalogs: `Glowdial/Localizable.xcstrings`, and `Glowdial/AppShortcuts.xcstrings` for the phrases that people say to Siri. The source language is American English.

To add a language, open the project's Info tab in Xcode, click + under Localizations, and choose it. Then translate both catalogs. In phrases, keep `${applicationName}` as it is.
