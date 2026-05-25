# Duck Player

Duck Player is a desktop-first media player. The first implementation target is a native Qt/QML application with a backend boundary that can be wired to libmpv.

## Current Status

The project currently contains:

- Qt/QML application scaffold
- Player controller exposed to QML
- Playback backend interface
- Direct libmpv backend loaded from `mpv-2.dll` or `libmpv-2.dll` at runtime
- mpv process backend with JSON IPC control
- Open URL dialog wired into the playlist
- Window-level drag-and-drop media opening
- Playlist model with persisted queue state
- Single-item removal for playlist and recent lists
- Recent-file history with persisted source list
- Persisted playback preferences for volume, mute, and speed
- Persisted window layout and playlist panel state
- Resume-position persistence
- Audio and subtitle track controls
- Native video surface handoff for the mpv process backend
- Non-commercial project license and packaged license checks
- Mock backend for early UI and control development

If `mpv-2.dll` or `libmpv-2.dll` is available, Duck Player uses direct libmpv playback. If not, it falls back to the mpv process backend when `mpv.exe` is available, then to the mock backend so the UI remains usable.

## License

Duck Player is licensed under the PolyForm Noncommercial License 1.0.0. Commercial use is not permitted under this project license. This is a source-available non-commercial license, not an OSI-approved open-source license.

See `LICENSE.md` for the full terms.

## Requirements

- Windows 10/11
- CMake 3.21 or newer
- Qt 6.5 or newer

Recommended Qt components:

- Qt Base
- Qt Declarative / Qt Quick
- Qt Quick Controls
- CMake integration tools
- Ninja
- One desktop compiler kit:
  - MinGW 64-bit, or
  - MSVC 2022 64-bit with Visual Studio 2022 C++ tools

## Configure

### Current Local Setup

This workspace has been configured with Qt `6.11.1` MinGW 64-bit:

```powershell
$env:Path = "C:\Qt\Tools\mingw1310_64\bin;C:\Qt\Tools\Ninja;C:\Qt\6.11.1\mingw_64\bin;$env:Path"
cmake -S . -B build-mingw -G Ninja -DCMAKE_PREFIX_PATH=C:/Qt/6.11.1/mingw_64 -DCMAKE_CXX_COMPILER=C:/Qt/Tools/mingw1310_64/bin/g++.exe
```

### MSVC Setup

If using Qt MSVC 2022 64-bit instead, set `CMAKE_PREFIX_PATH` to the Qt MSVC install directory:

```powershell
$env:CMAKE_PREFIX_PATH = "C:\Qt\<version>\msvc2022_64"
cmake -S . -B build
```

If your Qt version is installed somewhere else, replace the path with your local Qt directory that contains `lib\cmake\Qt6\Qt6Config.cmake`.

## Build

```powershell
.\scripts\build.ps1
```

## Run

```powershell
.\scripts\run.ps1
```

Open one or more files at startup:

```powershell
.\dist\duck-player\duck-player.exe "C:\Path\To\media.mkv"
```

For Visual Studio generator builds, the executable path may vary depending on the selected configuration and generator output layout.

## Optional mpv Runtime

Install mpv to enable real media playback:

```powershell
winget install --id shinchiro.mpv --source winget
```

Duck Player first looks for `mpv-2.dll` or `libmpv-2.dll` beside `duck-player.exe`, in the bundled `mpv` folder, beside `DUCK_PLAYER_MPV`, or at `DUCK_PLAYER_LIBMPV`:

```powershell
$env:DUCK_PLAYER_LIBMPV = "C:\Path\To\mpv-2.dll"
```

If `mpv-2.dll` is not available, Duck Player falls back to the process backend. Put `mpv.exe` beside `duck-player.exe`, put it in `build-mingw\mpv\mpv.exe`, or set:

```powershell
$env:DUCK_PLAYER_MPV = "C:\Path\To\mpv.exe"
```

For portable builds, `deploy.ps1` copies detected mpv/libmpv runtimes into `dist\duck-player\mpv`. You can pass explicit runtime paths:

```powershell
.\scripts\deploy.ps1 -MpvPath "C:\Path\To\mpv.exe" -LibMpvPath "C:\Path\To\libmpv-2.dll"
```

You can also unpack Windows mpv/libmpv portable packages into the project root, for example `mpv-v0.41.0-x86_64-pc-windows-msvc` and `mpv-dev-x86_64-20260517-git-059bc70`. Local `mpv` folders are ignored by Git, and the deploy scripts will copy the runtime into the build output.

To see which playback backend the current runtime will select:

```powershell
.\scripts\check-mpv-runtime.ps1
```

## Playlist

Use `Open` or `Add` to select one or more media files. Use `URL` or `Ctrl+L` to open a network media URL. The playlist is saved with `QSettings`, so the queue and selected index are restored next time the app starts.

Playback position is also stored per source. Reopening the same media resumes from the last saved position unless playback was stopped near the beginning or end.

Current playlist controls:

- Click a playlist item to play it
- Drag media files into the window to add and play them
- Drag a playlist item to reorder it
- Use `X` on a row to remove a playlist item
- Use `URL` or `Ctrl+L` to open a network media URL
- Use `Hide List`, `Playlist`, or `P` to collapse and reopen the side panel
- Use `Prev` and `Next` to move through the queue
- Use `Repeat` to cycle between off, all, and one
- Use `Shuffle` to randomize manual next/previous navigation
- Finished playback advances according to repeat and shuffle settings
- Use `Clear` to stop playback and empty the queue

Recent files are stored separately from the playlist. Use the `Recent` list in the side panel to reopen previously played media, use `X` to remove one recent item, or `Clear Recent` to reset the history.

## Playback Preferences

Duck Player persists volume, mute state, and playback speed with `QSettings`. Restored preferences are applied to the selected backend on startup, including both the direct libmpv backend and the mpv process fallback.

## Window Layout

Duck Player persists the normal window position, window size, and playlist panel expanded state with QML `Settings`, so the app opens back into the last working layout.

## Tracks And Subtitles

When mpv is available, Duck Player reads mpv's track list and exposes audio/subtitle selectors in the control bar.

Current track controls:

- Select audio track
- Select subtitle track
- Load an external subtitle file

## Embedded Video Surface

The QML stage creates a native child window and passes its window id to the libmpv and mpv process backends. The direct backend sets libmpv's `wid` option; the process backend passes the id through `--wid`, so video renders inside the Duck Player window instead of a separate mpv window.

The native video surface follows the QML stage geometry, hides with the parent window, and lets pointer input pass back to QML so Duck Player keeps keyboard focus. Double-click the video stage to toggle fullscreen.

## Make The Build Output Double-Clickable

The build output depends on Qt DLLs. If you open `build-mingw\duck-player.exe` directly, Windows may report missing Qt dependencies until the Qt runtime is deployed beside it.

For development, deploy dependencies into `build-mingw`:

```powershell
.\scripts\deploy-dev.ps1
```

Then open:

```powershell
.\build-mingw\duck-player.exe
```

## Create A Portable Local Build

For a cleaner local package, create a separate deployed folder:

```powershell
.\scripts\deploy.ps1
```

Then open:

```powershell
.\dist\duck-player\duck-player.exe
```

To create a versioned portable archive for release downloads:

```powershell
.\scripts\package-portable.ps1 -SkipDeploy
```

The archive is written to:

```text
dist\release\DuckPlayer-<version>-portable.zip
```

To smoke-check the portable output:

```powershell
.\scripts\smoke-portable.ps1 -SkipBuild
```

To smoke-check startup playback with a generated WAV sample:

```powershell
.\scripts\smoke-playback.ps1 -SkipBuild
```

To smoke-check with a local media file or directory:

```powershell
.\scripts\smoke-playback.ps1 -SkipBuild -MediaPath "G:\youtube-vedio"
```

To check third-party notice packaging:

```powershell
.\scripts\check-license-packaging.ps1
```

To run the full release readiness gate against an existing portable output:

```powershell
.\scripts\check-release-readiness.ps1 -SkipDeploy -PlaybackMediaPath "G:\youtube-vedio"
```

## Bump Release Version

Use the helper to update the CMake project version before preparing a release:

```powershell
.\scripts\bump-version.ps1 -Bump Patch
.\scripts\bump-version.ps1 -Bump Minor
.\scripts\bump-version.ps1 -Version 0.2.0
.\scripts\bump-version.ps1 -Bump Patch -WhatIf
```

The app metadata and installer output name use that CMake version by default.

## Create A Windows Installer

Install Inno Setup 6 and make sure `ISCC.exe` is on `PATH`, or pass its path explicitly:

```powershell
.\scripts\build-installer.ps1
```

By default, the installer version is read from `CMakeLists.txt` so it matches the app metadata. Pass `-Version` only for an intentional override.

If Inno Setup is not installed yet, validate installer inputs without compiling:

```powershell
.\scripts\build-installer.ps1 -SkipDeploy -PrepareOnly
```

The installer is written to:

```text
dist\installer\DuckPlayer-<version>-Setup.exe
```

The installer uses a per-user install path, includes `LICENSE.md` and `THIRD_PARTY_NOTICES.md`, and offers optional Open With registration for common media extensions.

## Generate Release Checksums

Generate SHA256 checksums for release artifacts before publishing:

```powershell
.\scripts\write-release-checksums.ps1
```

By default, the script includes the portable archive, portable executable, and installer when they exist. The checksum manifest is written to:

```text
dist\checksums\SHA256SUMS.txt
```

## Release Checklist

Use `docs\RELEASE_CHECKLIST.md` before publishing portable or installer builds. It covers versioning, non-commercial license visibility, Qt/mpv/FFmpeg notices, smoke checks, installer validation, and release notes.

Use `docs\RELEASE_NOTES_TEMPLATE.md` when drafting tagged release notes so download links, verification results, known issues, and license notices stay consistent.

## Windows File Associations

Portable builds can register Duck Player as an `Open With` option for common media extensions under the current Windows user:

```powershell
.\scripts\register-file-associations.ps1
```

To request Duck Player as the default handler where Windows allows user-level defaults:

```powershell
.\scripts\register-file-associations.ps1 -MakeDefault
```

To remove these entries:

```powershell
.\scripts\unregister-file-associations.ps1
```

To run a temporary association smoke test without touching real media extensions:

```powershell
.\scripts\smoke-file-associations.ps1 -SkipBuild
```

## Next Implementation Steps

1. Add installer smoke validation once an installer compiler is available in CI or the local environment.
2. Add release artifact manifest metadata.
