# Release Checklist

This checklist is for publishing Duck Player portable and installer builds.

## Release Scope

- Set the release version with `.\scripts\bump-version.ps1 -Version x.y.z` or `.\scripts\bump-version.ps1 -Bump Patch`; the app metadata and installer output use the CMake version by default.
- Confirm `README.md`, `SPELS.md`, and `THIRD_PARTY_NOTICES.md` describe the release state.
- Draft tagged release notes from `docs\RELEASE_NOTES_TEMPLATE.md`.
- Confirm `LICENSE.md` is present and states `PolyForm-Noncommercial-1.0.0`.
- Confirm the download page or release notes clearly say commercial use is not permitted.

## Third-Party Runtime Gate

- Record the exact Qt version and modules included by `windeployqt`.
- Record the exact mpv/libmpv package names, versions, and download sources.
- Confirm whether the bundled mpv/FFmpeg runtime is GPL or LGPL compatible with the intended distribution.
- Include runtime license files beside the bundled mpv runtime.
- Keep `THIRD_PARTY_NOTICES.md` in the portable and installer outputs.

## Portable Build

Run:

```powershell
.\scripts\deploy.ps1
.\scripts\check-release-readiness.ps1 -SkipDeploy
```

Expected portable output:

```text
dist\duck-player\duck-player.exe
dist\release\DuckPlayer-<version>-portable.zip
```

Before publishing the portable folder, confirm it contains:

- `duck-player.exe`
- `LICENSE.md`
- `THIRD_PARTY_NOTICES.md`
- Qt runtime DLLs and QML modules
- `mpv\mpv.exe` and/or `mpv\libmpv-2.dll`
- mpv/FFmpeg runtime license files

Create the release archive:

```powershell
.\scripts\package-portable.ps1 -SkipDeploy
```

## Installer Build

Install Inno Setup 6 and run:

```powershell
.\scripts\build-installer.ps1 -SkipDeploy
```

Expected installer output:

```text
dist\installer\DuckPlayer-<version>-Setup.exe
```

Before publishing the installer, confirm:

- The installer shows `LICENSE.md`.
- The installed app launches without extra PATH setup.
- Optional Open With registration appears in Windows for common media extensions.
- Uninstall removes app files, shortcuts, and installer-created file association keys.

## Release Checksums

Run:

```powershell
.\scripts\write-release-checksums.ps1
```

Publish `dist\checksums\SHA256SUMS.txt` beside the release artifacts.

## Release Notes

Use `docs\RELEASE_NOTES_TEMPLATE.md` for tagged release notes. Fill in the version, date, commit, artifact links, verification results, known issues, and non-commercial license notice before publishing.

## Final Smoke Checks

Run:

```powershell
.\scripts\check-release-readiness.ps1 -SkipDeploy -PlaybackMediaPath "G:\youtube-vedio"
```

Review any warnings before publishing. The playback smoke may warn that the app needed cleanup after close request; treat that as a known cleanup issue only if playback itself passed.
