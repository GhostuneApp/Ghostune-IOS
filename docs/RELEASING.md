# Releasing Ghostune

Ghostune ships as an `.ipa` attached to a GitHub release, and as an AltStore / SideStore source described by [`source.json`](../source.json) at the root of `main`.

Source address for users:

```
https://raw.githubusercontent.com/GhostuneApp/Ghostune-IOS/main/source.json
```

## Publish a new version

1. Bump `CFBundleShortVersionString` and `CFBundleVersion` in **both** `App/Info.plist` and `ShareExtension/Info.plist`.
2. Archive in Release and export the `.ipa` as `Ghostune.ipa`.
3. Create the GitHub release and attach the `.ipa`:
   ```sh
   gh release create v1.1 path/to/Ghostune.ipa --title "Ghostune 1.1" --notes-file notes.md
   ```
4. In `source.json`, add the new version **at the top** of `versions`, with:
   - `version`, `buildVersion`, `date`, `localizedDescription`, `minOSVersion`
   - `downloadURL`: `https://github.com/GhostuneApp/Ghostune-IOS/releases/download/v1.1/Ghostune.ipa`
   - `size`: the exact size of the `.ipa` in bytes (`stat -f %z Ghostune.ipa`)
5. Add the version to [`CHANGELOG.md`](../CHANGELOG.md), commit and push to `main`.

## Good to know

- With a free Apple ID, AltStore re-signs the app every 7 days (automatically while AltServer runs). The app and its share extension use 2 of the 10 App IDs allowed per week.
- The **Share → Ghostune** extension reads the app group that AltStore renames (`ALTAppGroups` key), so it works after re-signing.
- AltStore PAL (the official EU version) also requires a paid developer account and Apple notarization. This source targets classic AltStore and SideStore.
