# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Run

```bash
swift build                          # Debug build
swift build -c release               # Release build
swift run calcli <subcommand>        # Run directly
cp .build/release/calcli ~/bin/      # Install (~/bin must be in PATH)
```

No tests are configured. The project has no test targets.

## Architecture

Single-file Swift CLI (`Sources/CalCLI.swift`) using swift-argument-parser for subcommands and EventKit for Apple Calendar access. macOS 14+ only.

**Command structure**: `CalCLI` (root `@main`) with subcommands: `calendars`, `list`, `add`, `show`, `delete`, `date`. All calendar commands go through a shared `requestAccess()` function using `DispatchSemaphore` for synchronous EventKit access. The `date` subcommand is pure computation (no EventKit).

**Output**: All commands emit JSON via `printJSON()` (JSONSerialization with `.prettyPrinted` + `.sortedKeys`). Events are serialized through `eventToDict()`.

**Date parsing**: `parseDate()` accepts three formats: `yyyy-MM-dd HH:mm`, `yyyy-MM-dd`, and ISO 8601. All formatters use `en_US_POSIX` locale.

**Design intent**: Built for LLM tool integration — JSON-only output, date calculator to avoid LLM arithmetic errors with relative dates. Chinese weekday names (`weekday_zh`) included in date output.
