# Lilt

Lilt is a free, open-source macOS desktop lyrics app. It listens to what’s playing on your Mac, fetches synced lyrics from [LRCLIB](https://lrclib.net), and renders them as a living overlay on your desktop.

No subscription. No account. No telemetry. No Electron.

> Inspired by the visual spirit of VoxelVerse, but built as an original open-source app with its own name, UI, and code.

## Why Lilt

- **Desktop-native overlay** — lyrics sit on your desktop, above the wallpaper and behind your windows, in a transparent borderless panel.
- **Beautiful motion** — word-by-word reveals, fades, blur/focus, decoding, typewriter, karaoke wipe, echo, and more.
- **Automatic now playing** — detects Apple Music, Spotify, and other apps that expose macOS Now Playing info.
- **Free lyrics** — uses the LRCLIB public API (no API key, no paid service).
- **Private by default** — settings and lyrics cache stay on your Mac. Lilt only contacts LRCLIB to look up lyrics.
- **Made for Mac** — SwiftUI + AppKit, Apple Silicon ready, low-overhead rendering.

## Features

### Desktop lyrics overlay
- Transparent, borderless panel pinned to the desktop level — above the wallpaper, behind normal app windows.
- Never floats over your work, and never steals focus.
- Drag to position (when click-through is off).
- Works across multiple displays (main, active, all, or a specific display).
- Adjustable opacity, font size, width, alignment, and background style.
- Click-through mode so the overlay never steals mouse clicks.
- Hide when paused / hide when lyrics are unavailable.
- Light and dark appearances.

### Animation presets
Lilt ships with 11 animation styles, all rendered live:

| Preset | Feel |
|---|---|
| Afterglow | Words catch the light as they’re sung |
| Lilt | Soft, staggered float with an editorial slant |
| Karaoke | Clean color wipe with progress |
| Decode | Matrix-style glyph decode into the real line |
| Typewriter | Letter-by-letter reveal with a caret |
| Follow Focus | The sung word sharpens while the rest blurs |
| Echo | Quiet afterimages trail the active word |
| Monolith | Big type lands in blocks |
| Pulse | Capsule highlights with a small meter |
| Highlighter | A moving marker over warm, printed type |
| Poster | Stacked words, huge lavender serif, grainy dark pool and sketched marks |

Every preset is customizable (speed, glow, motion, font, colors, spacing, casing, line count). Poster also ships with the bundled **Playfair Display Italic** display serif (SIL Open Font License), so the style looks the same on every Mac without installing a font.

### Music detection
Lilt reads macOS Now Playing information through the system MediaRemote framework and uses AppleScript fallbacks for Apple Music and Spotify position/state when needed.

It tracks:
- song title
- artist
- album
- duration / playback position
- play/pause state
- artwork (for subtle color atmosphere)

When the song changes, lyrics update automatically.

### Lyrics
- Primary source: [LRCLIB](https://lrclib.net/docs) (`/api/get` with search fallback).
- Prefers synced LRC lyrics.
- Falls back to plain lyrics when no synced lyrics are available.
- Caches lyrics locally in Application Support.
- Handles instrumental tracks and missing lyrics gracefully.
- Never requires an API key or account.

### Customization
- Font family (built-in Apple fonts + installed system fonts).
- Font weight, size, letter spacing, alignment, uppercase.
- Text, highlight, secondary, and glow colors.
- Theme presets (Ember, Lilac, Porcelain, Tide, Moss, Rosewood, Noir) plus custom colors.
- Overlay width/opacity/background/corner feel.
- Upcoming line count (0–3).
- Track info visibility (auto/always/never).
- Timing offset (± seconds) for lyric sync.
- Live preview in the main window.

## Screenshots

> The app’s main window includes a live preview that uses the same renderer as the desktop overlay. Run the app and enable **Preview demo lyrics** to see animations immediately.

_Screenshots: run the app locally and capture the main window / desktop overlay on your Mac. The `screenshots/` folder is included for project assets._

## Requirements

- macOS 14 Sonoma or later
- Apple Silicon or Intel Mac (Apple Silicon recommended; developed for M1–M4)
- Xcode 16+ (to build from source)
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) (only if you want to regenerate the Xcode project)

## Build & run

### Option A — Xcode (recommended)

```bash
git clone https://github.com/<your-username>/lilt.git
cd lilt
open Lilt.xcodeproj
```

Then select the **Lilt** scheme and press **Run**.

### Option B — Command line

```bash
git clone https://github.com/<your-username>/lilt.git
cd lilt
xcodebuild -project Lilt.xcodeproj -scheme Lilt -configuration Debug -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO build
```

The built app will be in Xcode DerivedData (the build log prints the path).

### Regenerate the Xcode project

The repo includes the generated `Lilt.xcodeproj`, but you can regenerate it from `project.yml`:

```bash
brew install xcodegen
xcodegen generate
```

## Usage

1. Open Lilt.
2. Start playing a song in Apple Music, Spotify, or another Now Playing app.
3. Lilt detects the track and fetches lyrics from LRCLIB.
4. Lyrics appear on your desktop.
5. Turn **click-through** off to drag the overlay; turn it on when placed.
6. Customize preset, colors, font, size, and timing from the main window.
7. Closing the settings window hides it; Lilt keeps running on the desktop. Reopen it from the Dock, or use **Lilt → Quit Lilt** (⌘Q) to stop the lyrics.

### Tips
- **No lyrics?** Not every track is in LRCLIB yet. Lilt shows a calm “no lyrics” state and keeps trying the next track.
- **Sync feels off?** Use the timing offset slider (+/-) in *Lyrics & timing*.
- **Overlay in the way?** Enable click-through or lower the overlay opacity.
- **Want to position it?** Disable click-through and drag the overlay, or use Reset/Nudge controls.

## Privacy

Lilt is local-first:

- No analytics or telemetry.
- No accounts.
- No personal data collection.
- No listening history upload.
- Lyrics cache and settings are stored locally (Application Support / UserDefaults).

Network requests are only made to LRCLIB to look up lyrics for the currently playing track (title/artist/album/duration). See [LRCLIB](https://lrclib.net) for their service.

## Project structure

```text
Lilt/
  App/        App entry point and app state
  Domain/     Models (settings, lyrics, presets, themes)
  Services/   Now Playing monitor, LRCLIB client, cache, artwork colors
  Overlay/    Transparent NSPanel window/controller
  LyricsUI/   Lyric renderer and animation engine
  Views/      Main settings window
  Resources/  Assets, Info.plist, bundled fonts and their licenses
```

## Notes on macOS permissions

- Lilt does **not** require Accessibility permissions.
- AppleScript fallback for Apple Music/Spotify may prompt for Automation permission the first time it’s used (macOS controls this).
- MediaRemote now-playing access is used locally to read currently playing metadata.

## Development

Run tests:

```bash
xcodebuild -project Lilt.xcodeproj -scheme Lilt -destination 'platform=macOS' CODE_SIGNING_ALLOWED=NO test
```

## License

MIT — see [LICENSE](LICENSE).

## Credits

- Lyrics data provided by [LRCLIB](https://lrclib.net).
- **Playfair Display** by Claus Eggers Sørensen, bundled for the Poster preset under the SIL Open Font License. The license text lives in `Lilt/Resources/Fonts/OFL.txt`.
- Inspired by the desktop-lyrics concept popularized by VoxelVerse.
