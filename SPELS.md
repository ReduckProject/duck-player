# SPELS.md

## Duck Player Specification

This document captures the initial product and technical direction for Duck Player. The filename follows the requested `SPELS.md` name.

## Product Direction

Duck Player should be a local-first desktop media player focused on:

- Broad audio/video format support
- Fast startup
- Clean playback controls
- Reliable subtitles
- Good keyboard control
- Room for advanced playback features later

The project should avoid depending on browser media support as the primary playback engine.

## Recommended Implementation Plan

Use `Qt/QML + C++ + libmpv` for the first production-quality path.

Why this direction:

- `libmpv` gives strong real-world media compatibility through mpv and FFmpeg.
- Qt/QML provides a mature desktop UI toolkit with good cross-platform support.
- The player can stay native while still allowing a modern interface.
- Playback behavior can be expanded through mpv properties, commands, and events.

## Alternatives

### libVLC

Good option for broad format support and a mature media engine. It may be a better fit if the project later needs VLC ecosystem integration.

### Direct FFmpeg

Maximum control, but too expensive for the first version. It requires implementing audio/video sync, rendering, audio output, subtitles, seeking, and hardware decoding behavior manually.

### Web/Electron/Tauri With Browser Media

Fast UI development, but limited native format support unless paired with a native playback backend. Not recommended as the main engine for this project.

## MVP Scope

The first milestone should include:

- Open local media file
- Open URL
- Play, pause, stop
- Seek
- Volume and mute
- Playback speed
- Fullscreen mode
- Playlist
- Recent files
- Basic subtitle loading
- Keyboard shortcuts
- Audio and subtitle track selection

The first real playback bridge can use an external `mpv.exe` process controlled through mpv JSON IPC. This keeps the app useful while direct `libmpv` rendering and packaging are being designed.

Keyboard shortcut baseline:

```text
Space       Play / pause
Left        Seek backward
Right       Seek forward
Up          Volume up
Down        Volume down
F           Toggle fullscreen
M           Toggle mute
Ctrl+O      Open file
```

## Non-MVP Scope

These should be deferred until the core player is stable:

- Media library scanning
- Online metadata scraping
- Plugin system
- Skin/theme marketplace
- DLNA/Cast support
- Advanced audio effects
- Video filter editor
- Cloud sync

## Core Modules

```text
PlayerController
  Owns the high-level playback workflow.

IPlayerBackend
  Defines the engine boundary.

MpvBackend
  Dynamically loads mpv-2.dll and wraps libmpv commands, properties, and events.

MpvProcessBackend
  Fallback backend that launches mpv.exe and controls it through JSON IPC.

Track controls
  Expose audio tracks, subtitle tracks, and external subtitle loading from the backend to QML.

VideoSurfaceItem
  Provides a native child window id for the transitional mpv process backend and keeps the surface aligned with the QML stage.

Portable mpv runtime
  Copies detected mpv.exe and libmpv DLL runtimes beside portable builds so playback does not rely on PATH.
  Root-level `mpv-*` portable packages are treated as local runtime inputs and ignored by Git.

Portable smoke check
  Starts the deployed app from dist\duck-player and verifies it stays alive long enough to close cleanly.

Runtime diagnostics
  Reports whether the current launch will use libmpv, the mpv process backend, or the mock backend.

Startup media arguments
  Opens command-line file or URL arguments on launch so shell integration and playback smoke checks share the same path.

Open URL dialog
  Adds a QML input path for network media URLs and routes accepted values into the playlist.

Drag-and-drop opening
  Accepts dropped media URLs at the window level and routes them through the playlist open path.

File association scripts
  Register and unregister Duck Player as a current-user Windows Open With target for common media extensions.

File association smoke check
  Uses a temporary extension to verify current-user registration, shell launch, and cleanup without touching real media defaults.

Third-party notices
  Tracks Qt, mpv, and FFmpeg packaging obligations and checks that portable builds include notice material.

Project license
  Uses PolyForm Noncommercial 1.0.0 for Duck Player's own code and packages LICENSE.md with builds.

Installer packaging
  Builds a per-user Windows installer with Inno Setup from the deployed portable output.

Release readiness
  Documents publishing gates and runs build, packaging, license, runtime, portable, playback, and installer-input checks.

Release version stamping
  Uses the CMake project version for app metadata and installer output naming.

Version bump helper
  Updates the CMake project version explicitly or by major, minor, or patch increments before release preparation.

Release notes template
  Provides a tagged-release outline for downloads, changes, verification results, known issues, and non-commercial license notice.

Release checksums
  Writes a SHA256 manifest for release artifacts so published builds can be verified after download.

Portable archive packaging
  Creates a versioned zip of the deployed portable folder and verifies required release files inside it.

PlaylistService
  Manages queue order, repeat mode, shuffle, and current item.

PlaylistModel
  Exposes the current queue to QML and persists the queue, repeat mode, and shuffle state with QSettings.

Playlist reordering
  Moves playlist rows from QML through PlaylistModel::moveIndex while preserving the currently playing item.

Playlist item removal
  Removes individual rows from the playlist UI and keeps playback aligned when the current item is removed.

Collapsible playlist panel
  Lets the video stage reclaim the right side of the window while keeping the playlist one button or shortcut away.

Playback completion
  Advances the queue according to repeat and shuffle settings when playback ends naturally.

SubtitleService
  Loads external subtitles and exposes subtitle track state.

SettingsService
  Persists user preferences.

Playback preferences
  Restores volume, mute, and playback speed on startup and applies them to libmpv or the mpv process backend.

Window layout preferences
  Restores the normal window geometry and playlist panel expanded state between launches.

HistoryService
  Tracks recent files and resume positions.

Recent files
  Persists the latest opened media sources and exposes them in the side panel for quick replay.

Recent item removal
  Removes individual recent entries without clearing the whole history list.

Resume persistence
  Stores per-source playback positions and restores them when media is reopened.
```

## Data Model Sketch

```text
MediaItem
  id
  pathOrUrl
  title
  duration
  mediaType
  lastPosition

PlayerState
  status
  position
  duration
  volume
  muted
  playbackRate
  fullscreen
  currentItem

PlaylistState
  items
  currentIndex
  repeatMode
  shuffleEnabled
```

## Extension Strategy

The first backend should be `MpvBackend`, but the app should depend on `IPlayerBackend`.

This keeps the door open for:

- `VlcBackend`
- `FfmpegBackend`
- Test backend for automated UI tests
- Platform-specific backends if needed

## Packaging Notes

Windows should be the first packaging target.

Plan for:

- Bundled runtime dependencies
- Clear license documentation
- Portable build option
- File association support for portable builds
- File association smoke validation
- Installer build later

## Licensing Notes

Playback libraries can affect distribution rules. Before public release, confirm the exact licenses and build options for:

- libmpv
- FFmpeg build used by mpv
- Qt
- Any bundled codec or optional component

Avoid committing third-party binaries until the packaging and licensing approach is explicit. Keep `THIRD_PARTY_NOTICES.md` current and run `scripts\check-license-packaging.ps1` before publishing a portable build.
