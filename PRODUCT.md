# Product

<!-- impeccable:product-schema 1 -->

## Platform

ios

## Users
Today: the author, on their own iPhone. Goal: a public release later, so design for people who save sounds in TikTok collections and want to listen to them like a music library.
Main listening scenes (confirmed): at the gym / during sport (quick glances, big targets, sweaty hands, phone in a pocket or on a bench) and at home (background listening, AirPlay, browsing the library).

## Product Purpose
Ghostune turns a public TikTok collection link into an offline music library on the iPhone: it downloads the sound of every video, then plays it like a music app (background, lock screen, shuffle, repeat, queue, sleep timer, AirPlay, 10-band EQ). Success: TikTok sounds become as easy to keep, organise and play as songs.

## Positioning
Everything runs on the phone, with no server: yt-dlp runs inside the app through an embedded Python 3.14. A TikTok collection is the unit of import, and it stays in sync.

## Operating Context
Import: TikTok → Favoris → Collections → Partager → Copier le lien, then "+" in the app (or the share extension / `tiktokplayer://add?url=`). Collections must be public. Auto-sync at launch (at most every 30 min). Listening often happens screen-locked.

## Capabilities and Constraints
- Tabs: Accueil (liked, shuffle mix, recently played, collections & playlists, top of the moment; 8 customisable sections), Recherche (title, artist, @creator), Bibliothèque (liked, all sounds, history, playlists, collections), Réglages.
- Player: like, shuffle, repeat, queue (reorder/delete), sleep timer, AirPlay, 10-band EQ with 12 presets, video background (Canvas-like, HEVC 720p TikTok clips).
- Per-sound actions: play next, add to queue, add to playlist, like, rename, view on TikTok, delete.
- Edit collection/playlist: title, cover from photos, reorder, remove.
- Titles are cleaned of #hashtags. Sort: original, recent, title, artist, most played.
- SwiftUI + SwiftData. UI language: French.

## Brand Commitments
- Name: Ghostune. Mascot: Spooky, the little ghost who keeps your sounds (asset: `App/Assets.xcassets/Spooky.imageset/spooky.png`). Must stay.
- The video background in the player (TikTok clips behind the player) must stay.
- Standing visual preference (2026-12-02): the category standard, at the craft level of Spotify and Apple Music; no novelty world.

## Evidence on Hand
App icon and Spooky illustration in `App/Assets.xcassets`. No users, reviews, or metrics yet; do not invent any.

## Product Principles
- The sound is the content: TikTok's origin is a source, not the look.
- Usable in one glance and one thumb, mid-set at the gym.
- Offline and private by construction; never imply a server or an account.
- Spooky gives the app its character; the interface stays a tool.
