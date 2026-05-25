# Duck Player {{VERSION}} Release Notes

Release date: {{YYYY-MM-DD}}

## Summary

{{One or two sentences describing why this release matters.}}

## Downloads

- Portable archive: {{portable archive link}}
- Windows installer: {{installer link}}
- SHA256 checksums: {{checksum manifest link}}

## What's New

- {{Feature or workflow improvement}}
- {{Feature or workflow improvement}}

## Fixed

- {{Bug fix or reliability improvement}}

## Known Issues

- Playback smoke tests may need cleanup after close request; publish only after playback itself has passed.
- {{Any release-specific issue or "None known"}}

## Verification

- Version: `{{VERSION}}`
- Commit: `{{COMMIT}}`
- Portable smoke: {{passed or skipped with reason}}
- Portable archive: {{passed or skipped with reason}}
- Playback smoke: {{passed or skipped with reason}}
- Installer input validation: {{passed or skipped with reason}}
- Installer smoke: {{passed or skipped with reason}}
- License packaging: {{passed or skipped with reason}}
- Checksums: {{passed or skipped with reason}}

## License Notice

Duck Player is licensed under PolyForm Noncommercial 1.0.0. Commercial use is not permitted unless a separate commercial license is granted.

Bundled runtime components include Qt, mpv, and FFmpeg-related materials. Keep `THIRD_PARTY_NOTICES.md` and packaged runtime license files with every published build.

## Upgrade Notes

- Portable users can replace the previous portable folder with this release.
- Installer users can install over the previous per-user installation unless release notes say otherwise.
