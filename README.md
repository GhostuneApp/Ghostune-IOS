<p align="center"><img width="96" src="assets/icon.png" alt="Ghostune icon"></p>
<h1 align="center">Ghostune</h1>

<p align="center">
  <a href="#install">Install</a> •
  <a href="#features">Features</a> •
  <a href="#how-it-works">How it works</a> •
  <a href="#build-from-source">Build from source</a> •
  <a href="#faq">FAQ</a>
</p>

<p align="center">
  Your TikTok sounds, kept like your music.<br>
  Turn a public TikTok collection into an offline library on your iPhone, watched over by Spooky the ghost.
</p>

<p align="center">
  <a href="https://github.com/GhostuneApp/Ghostune-IOS/releases/latest"><img src="https://img.shields.io/github/v/release/GhostuneApp/Ghostune-IOS?style=flat-square&color=B38BFF&label=release" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/iOS-18%2B-B38BFF?style=flat-square" alt="iOS 18+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20SwiftData-7373FA?style=flat-square" alt="SwiftUI and SwiftData">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/GhostuneApp/Ghostune-IOS?style=flat-square&color=7373FA" alt="License"></a>
  <a href="https://ko-fi.com/ghostune"><img src="https://img.shields.io/badge/Ko--fi-support-B38BFF?style=flat-square&logo=ko-fi&logoColor=white" alt="Support Ghostune on Ko-fi"></a>
</p>

## Overview

Ghostune takes the link of a public TikTok collection, downloads the sound of every video onto your iPhone, and plays them back like a music app: in the background, on the lock screen, shuffled, in a queue, over AirPlay.

Everything happens on the phone. There is no server and no account: [yt-dlp](https://github.com/yt-dlp/yt-dlp) runs inside the app on an embedded Python 3.14. Your collections stay in sync, so a sound you save in TikTok shows up in Ghostune the next time you open it.

The interface is in French.

## Screenshots

<p align="center">
  <img src="assets/screenshots/home.jpg" width="30%" alt="Home: liked sounds, shuffle mix and collections">
  <img src="assets/screenshots/collection.jpg" width="30%" alt="A TikTok collection imported as a playlist">
  <img src="assets/screenshots/player.jpg" width="30%" alt="Player with the TikTok video playing behind it">
</p>

## Features

| Feature | What you can do |
|---|---|
| **Import a collection** | Share a collection from TikTok straight to Ghostune, or paste its link with **+**. A single video link works too. |
| **Offline library** | Every sound is stored on the iPhone. Browse liked sounds, all sounds, history, playlists and collections. |
| **Auto sync** | Collections refresh when the app opens (at most every 30 minutes). Your own order and removed sounds are kept. |
| **Player** | Background and lock-screen playback, shuffle, repeat, queue you can reorder, sleep timer, AirPlay. |
| **Sound** | Crossfade between tracks, volume levelling across sounds, and a 10-band equalizer with 12 presets. |
| **Video background** | The original TikTok clip loops behind the player, like a Canvas. Clips download in the background and can be cleared in one tap. |
| **Search** | Find sounds by title, artist or @creator, with the artists you keep most. |
| **Your home screen** | Show, hide and reorder the 8 home sections. Sort any list by original order, recent, title, artist or most played. |
| **Edit lists** | Rename a collection or playlist, pick a cover from your photos, reorder by drag and drop, remove sounds. |
| **Per-sound actions** | Long-press or swipe: play next, add to queue, add to playlist, like, rename, open in TikTok, delete. |
| **Clean titles** | Hashtags are stripped from titles automatically. |
| **Stays up to date** | Update yt-dlp from **Settings** when TikTok changes, without reinstalling the app. |

## Install

Ghostune is distributed as an `.ipa` through [AltStore](https://altstore.io) and [SideStore](https://sidestore.io). It is not on the App Store.

1. Install AltStore or SideStore on your iPhone.
2. Open **Sources**, tap **+** and add:
   ```
   https://raw.githubusercontent.com/GhostuneApp/Ghostune-IOS/main/source.json
   ```
3. Find Ghostune in the source and tap **Install**.

You can also download `Ghostune.ipa` from the [latest release](https://github.com/GhostuneApp/Ghostune-IOS/releases/latest) and sideload it with the tool of your choice.

With a free Apple ID, sideloaded apps must be re-signed every 7 days. AltStore and SideStore do it for you in the background.

## Usage

1. In TikTok, open **Profile → Favorites → Collections**, pick a collection and make sure it is **public**.
2. Tap **Share → Ghostune**. Or tap **Copy link** and paste it in Ghostune with **+**.
3. Spooky reads the collection and downloads the sounds. Pull down on a collection to sync it again.

Shortcuts and automations can open `tiktokplayer://add?url=<encoded link>`.

If downloads start failing, go to **Settings → Update yt-dlp**, then close and reopen the app.

## How it works

| Part | Role |
|---|---|
| `App/Core` | Library (SwiftData), download queue, audio player and equalizer, Swift ↔ yt-dlp bridge |
| `App/Views` | SwiftUI screens |
| `App/Bridge` | Starts the embedded Python interpreter and calls into it (Objective-C) |
| `Python/app/bridge.py` | Python functions the app calls: list a collection, download a sound or a clip |
| `ShareExtension` | The **Share → Ghostune** sheet, which hands links to the app through an app group |
| `Vendor/python` | `Python.xcframework` from [BeeWare Python-Apple-support](https://github.com/beeware/Python-Apple-support) (fetched, not committed) |
| `Python/app_packages` | yt-dlp and certifi, embedded in the app (fetched, not committed) |

## Build from source

You need a Mac with a recent Xcode (iOS 18 SDK or later), Python 3 with pip, and optionally [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
git clone https://github.com/GhostuneApp/Ghostune-IOS.git
cd Ghostune-IOS
./scripts/bootstrap.sh
open TikTokPlayer.xcodeproj
```

`bootstrap.sh` downloads Python for iOS into `Vendor/python` and installs yt-dlp and certifi into `Python/app_packages`.

In Xcode, set your own team under **Signing & Capabilities** for both targets (`TikTokPlayer` and `GhostuneShare`), and change the bundle identifiers if needed. Then pick your iPhone and press **⌘R**. The project keeps its technical name, `TikTokPlayer`.

If you edit `project.yml`, regenerate the project with `xcodegen generate`.

To release a new version, see [docs/RELEASING.md](docs/RELEASING.md).

## FAQ

**Does Ghostune need a TikTok account?**
No. It only reads public collections and never asks you to sign in.

**Why does a collection fail to import?**
It is most likely private. Make it public in TikTok, then try again. If every download fails, update yt-dlp from **Settings**.

**Where are my sounds stored?**
In the app's own storage on your iPhone, nowhere else. **Settings** shows how much space sounds and videos use, and lets you clear the videos.

## Support Ghostune

Ghostune is free, open source and has no ads or tracking. If it found a home on your iPhone, you can support its development on Ko-fi: it helps pay for the Apple developer fee and keeps new features coming.

<p align="center"><a href="https://ko-fi.com/ghostune"><img src="https://ko-fi.com/img/githubbutton_sm.svg" alt="Support Ghostune on Ko-fi"></a></p>

## Contributing

Bug reports and ideas are welcome in [Issues](https://github.com/GhostuneApp/Ghostune-IOS/issues). Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## Disclaimer

Ghostune is an independent project. It is not affiliated with, endorsed by or connected to TikTok or ByteDance.

It is meant for personal, offline listening of content you are allowed to keep. The sounds belong to their creators and rights holders: respect their work and the terms of the platforms you use.

## License

Ghostune is licensed under the [GNU General Public License v3.0](LICENSE).

It builds on [yt-dlp](https://github.com/yt-dlp/yt-dlp) (Unlicense) and [Python-Apple-support](https://github.com/beeware/Python-Apple-support) by BeeWare.

<p align="center"><sub>Made with 💜 by Spooky</sub></p>
