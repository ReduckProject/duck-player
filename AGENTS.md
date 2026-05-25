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

<!-- gitnexus:start -->
# GitNexus — Code Intelligence

This project is indexed by GitNexus as **duck-player** (798 symbols, 1644 relationships, 69 execution flows). Use the GitNexus MCP tools to understand code, assess impact, and navigate safely.

> If any GitNexus tool warns the index is stale, run `npx gitnexus analyze` in terminal first.

## Always Do

- **MUST run impact analysis before editing any symbol.** Before modifying a function, class, or method, run `gitnexus_impact({target: "symbolName", direction: "upstream"})` and report the blast radius (direct callers, affected processes, risk level) to the user.
- **MUST run `gitnexus_detect_changes()` before committing** to verify your changes only affect expected symbols and execution flows.
- **MUST warn the user** if impact analysis returns HIGH or CRITICAL risk before proceeding with edits.
- When exploring unfamiliar code, use `gitnexus_query({query: "concept"})` to find execution flows instead of grepping. It returns process-grouped results ranked by relevance.
- When you need full context on a specific symbol — callers, callees, which execution flows it participates in — use `gitnexus_context({name: "symbolName"})`.

## When Debugging

1. `gitnexus_query({query: "<error or symptom>"})` — find execution flows related to the issue
2. `gitnexus_context({name: "<suspect function>"})` — see all callers, callees, and process participation
3. `READ gitnexus://repo/duck-player/process/{processName}` — trace the full execution flow step by step
4. For regressions: `gitnexus_detect_changes({scope: "compare", base_ref: "main"})` — see what your branch changed

## When Refactoring

- **Renaming**: MUST use `gitnexus_rename({symbol_name: "old", new_name: "new", dry_run: true})` first. Review the preview — graph edits are safe, text_search edits need manual review. Then run with `dry_run: false`.
- **Extracting/Splitting**: MUST run `gitnexus_context({name: "target"})` to see all incoming/outgoing refs, then `gitnexus_impact({target: "target", direction: "upstream"})` to find all external callers before moving code.
- After any refactor: run `gitnexus_detect_changes({scope: "all"})` to verify only expected files changed.

## Never Do

- NEVER edit a function, class, or method without first running `gitnexus_impact` on it.
- NEVER ignore HIGH or CRITICAL risk warnings from impact analysis.
- NEVER rename symbols with find-and-replace — use `gitnexus_rename` which understands the call graph.
- NEVER commit changes without running `gitnexus_detect_changes()` to check affected scope.

## Tools Quick Reference

| Tool | When to use | Command |
|------|-------------|---------|
| `query` | Find code by concept | `gitnexus_query({query: "auth validation"})` |
| `context` | 360-degree view of one symbol | `gitnexus_context({name: "validateUser"})` |
| `impact` | Blast radius before editing | `gitnexus_impact({target: "X", direction: "upstream"})` |
| `detect_changes` | Pre-commit scope check | `gitnexus_detect_changes({scope: "staged"})` |
| `rename` | Safe multi-file rename | `gitnexus_rename({symbol_name: "old", new_name: "new", dry_run: true})` |
| `cypher` | Custom graph queries | `gitnexus_cypher({query: "MATCH ..."})` |

## Impact Risk Levels

| Depth | Meaning | Action |
|-------|---------|--------|
| d=1 | WILL BREAK — direct callers/importers | MUST update these |
| d=2 | LIKELY AFFECTED — indirect deps | Should test |
| d=3 | MAY NEED TESTING — transitive | Test if critical path |

## Resources

| Resource | Use for |
|----------|---------|
| `gitnexus://repo/duck-player/context` | Codebase overview, check index freshness |
| `gitnexus://repo/duck-player/clusters` | All functional areas |
| `gitnexus://repo/duck-player/processes` | All execution flows |
| `gitnexus://repo/duck-player/process/{name}` | Step-by-step execution trace |

## Self-Check Before Finishing

Before completing any code modification task, verify:
1. `gitnexus_impact` was run for all modified symbols
2. No HIGH/CRITICAL risk warnings were ignored
3. `gitnexus_detect_changes()` confirms changes match expected scope
4. All d=1 (WILL BREAK) dependents were updated

## Keeping the Index Fresh

After committing code changes, the GitNexus index becomes stale. Re-run analyze to update it:

```bash
npx gitnexus analyze
```

If the index previously included embeddings, preserve them by adding `--embeddings`:

```bash
npx gitnexus analyze --embeddings
```

To check whether embeddings exist, inspect `.gitnexus/meta.json` — the `stats.embeddings` field shows the count (0 means no embeddings). **Running analyze without `--embeddings` will delete any previously generated embeddings.**

> Claude Code users: A PostToolUse hook handles this automatically after `git commit` and `git merge`.

## CLI

| Task | Read this skill file |
|------|---------------------|
| Understand architecture / "How does X work?" | `.claude/skills/gitnexus/gitnexus-exploring/SKILL.md` |
| Blast radius / "What breaks if I change X?" | `.claude/skills/gitnexus/gitnexus-impact-analysis/SKILL.md` |
| Trace bugs / "Why is X failing?" | `.claude/skills/gitnexus/gitnexus-debugging/SKILL.md` |
| Rename / extract / split / refactor | `.claude/skills/gitnexus/gitnexus-refactoring/SKILL.md` |
| Tools, resources, schema reference | `.claude/skills/gitnexus/gitnexus-guide/SKILL.md` |
| Index, status, clean, wiki CLI commands | `.claude/skills/gitnexus/gitnexus-cli/SKILL.md` |

<!-- gitnexus:end -->
