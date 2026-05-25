# Duck Player

Duck Player is a desktop-first media player. The first implementation target is a native Qt/QML application with a backend boundary that can be wired to libmpv.

## Current Status

The project currently contains:

- Qt/QML application scaffold
- Player controller exposed to QML
- Playback backend interface
- mpv process backend with JSON IPC control
- Playlist model with persisted queue state
- Resume-position persistence
- Mock backend for early UI and control development

If `mpv.exe` is available, Duck Player uses mpv for real playback. If `mpv.exe` is not found, it falls back to the mock backend so the UI remains usable.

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

For Visual Studio generator builds, the executable path may vary depending on the selected configuration and generator output layout.

## Optional mpv Runtime

Install mpv to enable real media playback:

```powershell
winget install --id shinchiro.mpv --source winget
```

Alternatively, put `mpv.exe` beside `duck-player.exe`, put it in `build-mingw\mpv\mpv.exe`, or set:

```powershell
$env:DUCK_PLAYER_MPV = "C:\Path\To\mpv.exe"
```

## Playlist

Use `Open` or `Add` to select one or more media files. The playlist is saved with `QSettings`, so the queue and selected index are restored next time the app starts.

Playback position is also stored per source. Reopening the same media resumes from the last saved position unless playback was stopped near the beginning or end.

Current playlist controls:

- Click a playlist item to play it
- Use `Prev` and `Next` to move through the queue
- Use `Clear` to stop playback and empty the queue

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

## Next Implementation Steps

1. Add subtitle and audio-track controls.
2. Add repeat and shuffle modes.
3. Embed the mpv render target into the Qt window.
4. Replace the process backend with direct `libmpv` integration when dependency packaging is settled.
