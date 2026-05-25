# Third-Party Notices

This file tracks third-party runtime notices for Duck Player packaging. It is a working checklist for release packaging, not legal advice. Before publishing a build, confirm the exact license terms for the specific binaries you distribute.

## Duck Player

Duck Player's own project code is licensed under the PolyForm Noncommercial License 1.0.0. Commercial use is not permitted under this project license.

Release checklist:

- Include `LICENSE.md` in portable and installer packages.
- Include this notice file in portable and installer packages.
- Make the non-commercial license restriction visible on any download page.

## Qt Runtime

Duck Player uses Qt 6 modules including Qt Quick, Qt Quick Controls, Qt Network, Qt QML, and their runtime dependencies deployed by `windeployqt`.

Qt is available under commercial and open-source licensing options. For open-source Qt, LGPLv3 is commonly available for Qt applications when its conditions are met, while some Qt modules are GPL-only. Confirm the exact modules deployed in `dist\duck-player` before release.

Release checklist:

- Include this notice file in the portable package.
- Keep Qt DLL names unchanged.
- Use dynamic linking for Qt runtime DLLs.
- Confirm whether the release is covered by a commercial Qt license or by open-source Qt terms.
- Include or link to the corresponding Qt license texts, third-party attributions, and source offer required by the chosen Qt license.
- Recheck the deployed Qt modules if the QML imports or Qt components change.

Sources:

- https://doc.qt.io/qt-6/licensing.html

## mpv / libmpv Runtime

Duck Player can use `mpv-2.dll`/`libmpv-2.dll` through the dynamic libmpv backend, or `mpv.exe` through the fallback process backend. The project does not commit mpv binaries; packaging scripts copy a locally installed or explicitly provided runtime.

mpv is GPLv2-or-later by default. It can be built as LGPLv2.1-or-later only when GPL-only files are excluded, and linked libraries can still affect the final license. In particular, an FFmpeg build used by mpv can make the distributed runtime GPL depending on its configure options and linked libraries.

Release checklist:

- Record the exact mpv runtime source, version, and build provenance.
- Bundle the runtime's license, copyright, and source-offer files with the portable package.
- Preserve original DLL and executable names.
- If relying on LGPL-mode mpv/libmpv, confirm the runtime was actually built without GPL-only mpv files and without GPL FFmpeg components.
- If distributing a GPL mpv/FFmpeg runtime, confirm the whole distribution strategy is compatible with GPL obligations.
- Host or provide the corresponding source code and build configuration required by the runtime licenses.

Sources:

- https://github.com/mpv-player/mpv/blob/master/Copyright
- https://ffmpeg.org/legal.html

## FFmpeg

FFmpeg is commonly part of mpv Windows runtimes. FFmpeg is LGPLv2.1-or-later by default, but optional GPL components and build flags can make the resulting FFmpeg binaries GPL.

Release checklist:

- Obtain the FFmpeg configure line used by the bundled mpv runtime.
- Confirm whether `--enable-gpl` or `--enable-nonfree` was used.
- Include FFmpeg license texts and the corresponding-source path required by the runtime's license.
- Mention FFmpeg in any download page, about box, or release notes as required by the selected compliance path.

Sources:

- https://ffmpeg.org/legal.html

## Release Gate

Run these before publishing a portable build:

```powershell
.\scripts\deploy.ps1 -MpvPath "C:\Path\To\mpv.exe"
.\scripts\check-mpv-runtime.ps1 -RequireRealPlayback
.\scripts\check-license-packaging.ps1 -Strict
.\scripts\check-release-readiness.ps1 -SkipDeploy
```

Run these before publishing an installer build:

```powershell
.\scripts\build-installer.ps1
.\scripts\check-license-packaging.ps1 -Strict
.\scripts\check-release-readiness.ps1 -SkipDeploy
```
