# AGENTS.md

## Project Goal

Duck Player is planned as a desktop-first media player with broad format support, a clean playback experience, and an architecture that can grow beyond a single playback backend.

The preferred first implementation path is:

- UI: Qt/QML
- Core language: C++
- Playback backend: libmpv
- Platform target: Windows first, with room for Linux/macOS later

## Working Principles

- Keep playback logic separate from UI components.
- Build around a backend adapter interface instead of calling libmpv directly from every screen.
- Prefer small, testable services for playlist, history, metadata, subtitles, shortcuts, and settings.
- Keep QML-facing models narrow and state-focused; player commands should still flow through controller/backend boundaries.
- Avoid committing IDE, machine-local, generated, or dependency files.
- Keep user-facing behavior stable before adding advanced features.

## Suggested Architecture

```text
Duck Player
  UI Layer
    QML views
    Controls
    Theme
    Window management

  Application Core
    PlayerController
    PlayerState
    PlaylistService
    SettingsService
    ShortcutService

  Backend Layer
    IPlayerBackend
    MpvBackend

  Media Services
    MetadataService
    SubtitleService
    HistoryService
    FileAssociationService
```

## Backend Boundary

All playback engines should implement a shared backend contract. The UI should talk to `PlayerController`, not directly to `MpvBackend`.

Expected backend capabilities:

- Open local files and URLs
- Play, pause, stop
- Seek absolute and relative positions
- Set volume and mute state
- Set playback speed
- Report duration, position, buffering state, and errors
- Load external subtitles
- Switch audio and subtitle tracks

## Coding Conventions

- Use clear names over abbreviations.
- Keep platform-specific code isolated.
- Keep comments rare and useful.
- Prefer explicit ownership and lifetime management in C++.
- Do not introduce a large framework or service unless it solves a real boundary problem.

## Git Hygiene

Do not commit:

- `.idea/`
- `*.iml`
- Build directories
- Dependency caches
- Logs
- Local environment files

Before committing, check:

```bash
git status --short
```

Only source files, documentation, project configuration, and intentional assets should be staged.

## First Milestone

The first usable version should support:

- Open media file
- Play and pause
- Seek bar
- Volume control
- Fullscreen video
- Basic playlist
- Keyboard shortcuts
- Remember recent files

Advanced codec handling, library scanning, themes, and online metadata can wait until the core player feels solid.
