---
name: Ghostune
description: TikTok sounds kept as an offline music library, in a night-violet shell that Spooky watches over.
colors:
  spooky-lavender: "#B38BFF"
  lavender-ink: "#1A1030"
  night-indigo: "#7373FA"
  spooky-night: "#14032B"
  night-ground: "#0C0A12"
  raised-surface: "#17141F"
  row-surface: "#221E2C"
  text-primary: "#FFFFFF"
  text-secondary: "#A59FB4"
  failed-coral: "#FF7A85"
typography:
  large-title:
    fontFamily: "SF Pro Display, -apple-system, system-ui"
    fontSize: "34px"
    fontWeight: 700
    lineHeight: 1.2
  title:
    fontFamily: "SF Pro Display, -apple-system, system-ui"
    fontSize: "28px"
    fontWeight: 700
    lineHeight: 1.2
  section-title:
    fontFamily: "SF Pro Display, -apple-system, system-ui"
    fontSize: "22px"
    fontWeight: 700
    lineHeight: 1.27
  headline:
    fontFamily: "SF Pro Text, -apple-system, system-ui"
    fontSize: "17px"
    fontWeight: 600
    lineHeight: 1.3
  body:
    fontFamily: "SF Pro Text, -apple-system, system-ui"
    fontSize: "17px"
    fontWeight: 400
    lineHeight: 1.3
  subheadline:
    fontFamily: "SF Pro Text, -apple-system, system-ui"
    fontSize: "15px"
    fontWeight: 600
    lineHeight: 1.33
  footnote:
    fontFamily: "SF Pro Text, -apple-system, system-ui"
    fontSize: "13px"
    fontWeight: 600
    lineHeight: 1.38
  caption:
    fontFamily: "SF Pro Text, -apple-system, system-ui"
    fontSize: "12px"
    fontWeight: 400
    lineHeight: 1.33
    fontFeature: "tnum"
  caption-label:
    fontFamily: "SF Pro Text, -apple-system, system-ui"
    fontSize: "11px"
    fontWeight: 500
    lineHeight: 1.18
rounded:
  artwork: "6px"
  tile: "8px"
  mini-player: "10px"
  banner: "12px"
  card: "14px"
  hero-artwork: "16px"
  capsule: "999px"
spacing:
  hairline: "2px"
  xs: "6px"
  sm: "8px"
  md: "12px"
  gutter: "16px"
  grid: "14px"
  section: "26px"
components:
  play-button-player:
    backgroundColor: "{colors.text-primary}"
    textColor: "{colors.night-ground}"
    rounded: "{rounded.capsule}"
    size: "80px"
  play-button-list:
    backgroundColor: "{colors.spooky-lavender}"
    textColor: "{colors.lavender-ink}"
    rounded: "{rounded.capsule}"
    size: "56px"
  filter-chip:
    backgroundColor: "{colors.row-surface}"
    textColor: "{colors.text-primary}"
    typography: "{typography.subheadline}"
    rounded: "{rounded.capsule}"
    padding: "0 14px"
    height: "32px"
  filter-chip-selected:
    backgroundColor: "{colors.spooky-lavender}"
    textColor: "{colors.lavender-ink}"
    typography: "{typography.subheadline}"
    rounded: "{rounded.capsule}"
    padding: "0 14px"
    height: "32px"
  quick-tile:
    backgroundColor: "{colors.raised-surface}"
    textColor: "{colors.text-primary}"
    typography: "{typography.footnote}"
    rounded: "{rounded.tile}"
    height: "56px"
  pill-button-secondary:
    backgroundColor: "{colors.raised-surface}"
    textColor: "{colors.text-primary}"
    typography: "{typography.subheadline}"
    rounded: "{rounded.capsule}"
    padding: "10px 16px"
  status-banner:
    backgroundColor: "{colors.raised-surface}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.banner}"
    padding: "10px 14px"
  grouped-card:
    backgroundColor: "{colors.raised-surface}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.card}"
  list-row:
    backgroundColor: "{colors.row-surface}"
    textColor: "{colors.text-primary}"
    typography: "{typography.headline}"
  mini-player:
    backgroundColor: "{colors.row-surface}"
    textColor: "{colors.text-primary}"
    rounded: "{rounded.mini-player}"
---

# Design System: Ghostune

## Overview

**Creative North Star: "The Night Shelf"**

Ghostune plays the music-app category standard straight, at the craft level of Spotify and Apple Music: native tab bar, navigation stacks, sheets, SF Pro with Dynamic Type, SF Symbols, square artworks with continuous corners. There is no novelty layout. The one owned idea is colour: Spooky's night violet tints the whole shell (the ground, the raised surfaces, the secondary text all lean violet), and the player screen takes its colour from the sound itself, either the TikTok clip playing full-bleed or a colour sampled from the artwork, under a dark scrim.

Density is library density: tight grids of 56 pt quick tiles, 140 to 150 pt carousel artworks, list rows on 48 pt artworks. Everything reads in one glance and works with one thumb, because the main listening scenes are mid-set at the gym and in the background at home. Targets are never smaller than 44 pt, and the player's play button is 80 pt.

The app is always dark (`preferredColorScheme(.dark)`). Spooky, the ghost mascot, gives the shell its character in the header, empty states and onboarding; the interface itself stays a tool.

**Key Characteristics:**
- Category-standard iOS structure: tab bar, large titles, grouped lists, sheets, SF Symbols.
- One violet-tinted dark ground with two raised steps; no light mode.
- One interactive tint, Spooky lavender, with dark violet ink on top of it.
- Player and collection headers coloured by the content (video, or artwork colour fading into the ground).
- Square artworks with small continuous corners; capsules for chips and pills; circles for play.

## Colors

A near-black violet ground with two tonal steps above it, one lavender tint for anything interactive, and content-derived colour on the player and collection headers.

### Primary
- **Spooky Lavender** (`spooky-lavender`): the one tint for interactive state. Set app-wide via `.tint`: the selected tab, the selected filter chip, the list play button, shuffle and repeat when on, the like heart when filled, the current track's title and waveform, toggles, sliders outside the player, the active EQ preset, the "on" dot under player toggles.
- **Lavender Ink** (`lavender-ink`): dark violet used only on top of lavender: the play glyph on the list play button, the selected chip's label, the heart on the "Titres likés" tile.

### Secondary
- **Night Indigo** (`night-indigo`): the blue-violet partner of lavender, used only inside the Spooky gradient (indigo to lavender, top-leading to bottom-trailing) on symbol covers, the empty-artwork placeholder (at 35% opacity), import-sheet result icons and the EQ curve stroke. Never a standalone control colour.

### Tertiary
- **Failed Coral** (`failed-coral`): the one status colour, for a sound whose download failed (its subtitle and its retry button).

### Neutral
- **Night Ground** (`night-ground`): the background of every screen, lists and scroll views included (`themedBackground()`), and the colour the player and collection header gradients fade into.
- **Raised Surface** (`raised-surface`): first step up: quick tiles, the sync banner, the "Personnaliser l'accueil" pill, settings cards, EQ cards, import-sheet cards.
- **Row Surface** (`row-surface`): second step up: grouped list rows, unselected filter chips, flat symbol-cover squares, the mini-player's base before the artwork colour lands.
- **Spooky Night** (`spooky-night`): the logo's night navy, used as the header tint of a collection whose cover is a symbol or has no usable colour.
- **Text Primary** (`text-primary`): system primary label in dark mode; titles and body.
- **Text Secondary** (`text-secondary`): violet-leaning secondary text for collection subtitles and "Tout voir" links. Elsewhere the build uses the system `.secondary` / `.tertiary` label styles, which sit at the same visual step.

### Named Rules

**The One Tint Rule.** Spooky lavender marks what is interactive and what is on: selected, playing, liked, enabled. It is never a decorative fill for a surface that does nothing. The one non-interactive use is the soft lavender halo behind Spooky's illustration in empty states and the About card.

**The Ink-On-Lavender Rule.** Anything set on a lavender fill uses Lavender Ink, not white.

**The Content Colours The Player Rule.** The player ground and the collection header take their colour from the sound (the TikTok clip, or the artwork's dominant hue clamped to saturation 0.45 to 0.85 and brightness 0.42 to 0.52; greys fall back to a charcoal at brightness 0.24 to 0.30), then fade to Night Ground. The shell never paints these with a brand colour.

## Typography

**Display Font:** SF Pro (system), via Dynamic Type text styles
**Body Font:** SF Pro (system)
**Label/Mono Font:** SF Pro with monospaced digits for every time and count that ticks

**Character:** The native system face at native text styles, so the app scales with Dynamic Type and sits beside Apple Music without friction. Hierarchy comes from weight and size only; there is no second family.

### Hierarchy
- **Large Title** (bold, 34 pt): the Accueil header, beside Spooky.
- **Title** (bold, 28 pt): the collection or playlist name under its cover.
- **Section Title** (bold, 22 pt): home section headers ("Tes collections", "Écoutés récemment"), the player's track title, empty-state headlines.
- **Headline** (semibold, 17 pt): list-row titles in Bibliothèque, sheet rows, card titles.
- **Body** (regular, 17 pt; semibold when it is the current track): track-row titles.
- **Subheadline** (15 pt; semibold for tile and card titles, medium for chips and carousel titles, regular for secondary lines): chips, carousel captions, the mini-player title, banner text.
- **Footnote** (semibold, 13 pt): quick-tile titles (two lines max) and the player's context title.
- **Caption** (regular, 12 pt, monospaced digits where numeric): artist and creator lines, durations, elapsed and remaining time, "46 sons".
- **Caption Label** (medium, 11 pt): the labels under the player's action row (AirPlay, Vidéo, Égaliseur, Minuteur, Plus, File) and the EQ band values.

### Named Rules

**The Text Styles Only Rule.** Use the system text styles so Dynamic Type works; a fixed point size is reserved for glyphs inside fixed-size controls (the 32 pt play glyph in the 80 pt button, icon tiles, symbol covers sized as a fraction of the cover).

**The Ticking Digits Rule.** Every time, duration and count that changes while you look at it uses monospaced digits.

## Layout

A single column with the standard 16 pt side gutter. The home screen stacks sections 26 pt apart, with 14 pt between a header and its content. The quick-access block is a two-column grid of 56 pt tiles with 8 pt gaps; artwork grids use two flexible columns with 14 pt horizontal and 18 pt vertical gaps. Carousels scroll horizontally with 14 pt (16 pt for artists) between items: recent sounds at 140 pt, collections at 150 pt, artists as 110 pt circles. Filter chips sit in a horizontal scroller, 8 pt apart.

List rows put a 48 pt artwork (56 pt for library entries) 12 pt from a two-line text stack (3 pt apart), with the duration or state trailing. Header controls are 44 pt square. The mini-player floats above the tab bar with its own 2 pt progress hairline. The player is a full-screen cover laid out top to bottom: a dismiss chevron and context title, a 310 pt artwork or clear space for the video, title and artist with the like button, the scrubber with elapsed and remaining time, the transport row (shuffle, previous, 80 pt play, next, repeat) and an evenly spread row of captioned actions.

## Elevation & Depth

Depth is tonal first: Night Ground, then Raised Surface, then Row Surface. Shadows are kept for things that float above content or stand for the sound itself, and they are always soft, black and offset downward. Material blur (`ultraThinMaterial`) is kept for small overlays on top of imagery or content: the playing badge on a carousel artwork, the "Vidéo en téléchargement…" label, the "Annuler" pill during a sync.

### Shadow Vocabulary
- **Floating mini-player** (black 45%, radius 14, y 6): the mini-player above the tab bar.
- **Hero artwork** (black 50 to 55%, radius 24 to 30, y 14 to 16): the 310 pt player artwork and the collection header cover.
- **Spooky halo** (lavender 50 to 60%, radius 16 to 24, y 6 to 8): behind the Spooky illustration in empty states, import progress and the About card. Only on Spooky.

### Named Rules

**The Flat Shelf Rule.** Tiles, chips, cards and rows sit flat on the ground. Only the mini-player and hero artworks cast a shadow.

## Shapes

Small continuous corners on squares, capsules on anything pressable that carries text, circles for play and avatars. Artwork is always square. Corners grow with the object: 6 pt on a row artwork, 8 pt on tiles and on covers 160 pt and larger (covers below that take 5% of their side), 10 pt on the mini-player, 12 pt on banners and stat cards, 14 pt on grouped cards, 16 pt on the player's hero artwork. Gradient symbol covers round at 12% of their side. A 2×2 artwork mosaic is clipped as one square, with no gaps between its quarters. While the player is dragged down, its whole sheet rounds progressively up to 28 pt.

## Components

### Buttons
- **Player play** (`play-button-player`): an 80 pt white circle with a 32 pt bold play or pause glyph in Night Ground, swapped with a symbol replace transition; the category-standard white control, because the ground behind it is the sound's colour.
- **List play** (`play-button-list`): a 56 pt lavender circle with a Lavender Ink glyph, beside a 48 pt lavender shuffle glyph on collection headers.
- **Icon buttons:** bare SF Symbols in a 44 pt square; off state in secondary label, on state in lavender with a 4 pt lavender dot below (shuffle, repeat, player toggles).
- **Secondary pill** (`pill-button-secondary`): subheadline semibold on Raised Surface in a capsule, 16 by 10 pt padding ("Personnaliser l'accueil"). Over content it becomes material blur.
- **Prominent:** the system bordered-prominent capsule in lavender, for the one primary action of an empty state or import sheet ("Ajouter une collection", "Ajouter").
- **Feedback:** every button carries a haptic (`hapticButtonStyle`), medium on play, rigid on skip, selection on toggles.

### Chips
- **Style** (`filter-chip`): capsule on Row Surface, subheadline medium, 14 pt horizontal padding, at least 32 pt tall.
- **State** (`filter-chip-selected`): lavender fill, Lavender Ink label, semibold; tapping the selected chip returns to "Tout". EQ presets reuse the chip shape on Raised Surface.

### Cards / Containers
- **Quick tile** (`quick-tile`): a 56 pt tall Raised Surface strip, 8 pt corners, a flush 56 pt cover on the left (artwork, mosaic or a flat symbol square), a two-line footnote title, and a lavender waveform plus lavender title when it is playing.
- **Status banner** (`status-banner`): Raised Surface, 12 pt corners, 14 by 10 pt padding; sync and download state.
- **Grouped card** (`grouped-card`): Raised Surface, 14 pt corners, for settings blocks, EQ, and import-sheet sections (16 to 18 pt corners on the larger import cards).
- **Library shelf** (`library-shelf`): the Bibliothèque screen. Plain shortcut rows on Night Ground (lavender glyph, body title, monospaced count, chevron, hairline separators inset to the text), then "Collections TikTok" and "Playlists" as title2 bold headings over a two-column grid of square covers (8 pt corners), a subheadline title and a secondary count; a 4 pt lavender bar on the cover while a collection downloads, a lavender waveform and title while that list plays. Long-press offers Lire, Lecture aléatoire and Supprimer (confirmed). No gradient tiles and no grey "add" rows here: adding lives in the toolbar "+" and in the empty-shelf pill.
- **Grouped lists:** system inset-grouped lists on Night Ground with Row Surface rows and system hairline separators.

### Inputs / Fields
- **Style:** the link field is a Raised Surface card with 14 pt corners.
- **Focus:** a 1.5 pt lavender stroke appears on focus; no glow.
- **Sliders and toggles:** system controls tinted lavender; the player scrubber is tinted white.

### Navigation
- **Tab bar:** the system tab bar (Accueil, Recherche, Bibliothèque), lavender for the selected tab.
- **Headers:** Accueil uses a custom large-title row (34 pt Spooky avatar, "Accueil", 44 pt "+" and settings buttons); other screens use the system navigation bar with large titles. Collection screens hide the bar background so the header gradient runs under it.

### Track Row
Artwork 48 pt with 6 pt corners, body title (semibold and lavender when current), caption subtitle in secondary text with a lavender heart when liked, trailing duration in monospaced caption or an animated lavender waveform when playing. Pending sounds sit at 60% opacity with a download glyph; failed sounds show a coral subtitle and a coral retry button.

### Mini-player
A floating card above the tab bar: Row Surface overlaid with the artwork's colour at 92%, 10 pt corners, floating shadow, 44 pt like and play targets, a 2 pt white progress hairline on a 15% white track. Swipe sideways to change track (the content fades as it moves); tap to open the player.

### Player Ground
The clip plays full-bleed behind the controls; without a clip, the artwork's colour fades to Night Ground with the blurred artwork at 40% above it. A scrim runs black 50% at the top, clear through the middle, then Night Ground 82% at 64% height to solid Night Ground at 88%, so controls stay legible on any video.

### Symbol Covers
Two kinds of cover stand in for system lists. Gradient covers (12% corners, bold white symbol at 40% of the side) run pink to lavender for Favoris, blue to lavender for Récents, indigo to lavender by default. Flat covers (a symbol at 38% of the side on Row Surface, lavender glyph) sit flush in quick tiles; the "Titres likés" tile inverts to a lavender square with an ink heart.

## Do's and Don'ts

### Do:
- **Do** paint every screen with Night Ground through `themedBackground()`, lists and scroll views included.
- **Do** build raised elements from the two steps only: Raised Surface for tiles, banners and cards, Row Surface for rows and chips.
- **Do** keep Spooky lavender for interactive and "on" state, with Lavender Ink on any lavender fill.
- **Do** colour the player and collection headers from the content, fading to Night Ground.
- **Do** keep every touch target at 44 pt or more, and the player's play button at 80 pt.
- **Do** use system text styles, SF Symbols and system controls tinted lavender.
- **Do** use monospaced digits for times, durations and counts.

### Don't:
- **Don't** introduce a light theme or a second interactive accent.
- **Don't** put white text on a lavender fill.
- **Don't** cast shadows from tiles, chips, cards or rows; shadows belong to the mini-player, hero artworks and Spooky's halo.
- **Don't** use Night Indigo outside the Spooky gradient.
- **Don't** paint the player ground with a brand colour when the sound has its own.
