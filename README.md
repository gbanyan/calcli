# calcli

Swift CLI tool for Apple Calendar via EventKit. Full read/write access with JSON output, designed for LLM tool integration.

## Install

```bash
swift build -c release
cp .build/release/calcli ~/bin/
```

Requires `~/bin` in your `PATH`:
```bash
export PATH="$HOME/bin:$PATH"
```

### Permissions

On first run, macOS will prompt for calendar access. Grant it in **System Settings > Privacy & Security > Calendars**.

## Usage

```bash
# List all calendars
calcli calendars

# List today's events
calcli list

# List events in a date range
calcli list --from 2026-03-19 --to 2026-03-21

# Filter by calendar
calcli list --from 2026-03-19 --to 2026-03-19 --calendar "個人"

# Add an event
calcli add --title "Meeting" --start "2026-03-20 09:00" --end "2026-03-20 10:00"
calcli add --title "Day Off" --start "2026-03-21" --end "2026-03-21" --all-day --calendar "個人"

# Options: --calendar, --location, --notes, --all-day

# Show event details
calcli show --id <eventID>

# Delete an event
calcli delete --id <eventID>
```

### Date calculator

Built-in date calculation to avoid LLM arithmetic errors with relative dates.

```bash
# Today's date and weekday
calcli date --today

# Next Thursday
calcli date --next thu

# Thursday after next (skip 1 week)
calcli date --next thu --skip 1

# 14 days from today
calcli date --offset 14

# 3 days ago
calcli date --offset -3

# Next Monday from a specific date
calcli date --next mon --from 2026-04-01
```

Weekday values: `mon`, `tue`, `wed`, `thu`, `fri`, `sat`, `sun`

Output includes `date`, `weekday`, `weekday_zh` (e.g., 週四), and offset info.

### Date formats

- `yyyy-MM-dd HH:mm` — e.g., `2026-03-20 09:00`
- `yyyy-MM-dd` — e.g., `2026-03-20` (midnight)
- ISO 8601 — e.g., `2026-03-20T09:00:00Z`

## Output

All commands output JSON. Event objects include: `id`, `title`, `start`, `end`, `allDay`, `calendar`, and optional `location`, `notes`, `url`.

## Architecture

- **Package**: Swift Package Manager with [swift-argument-parser](https://github.com/apple/swift-argument-parser)
- **Platform**: macOS 14+
- **Framework**: EventKit (native Apple calendar API)
- **Entry point**: `Sources/CalCLI.swift`

## Files

| File | Description |
|------|-------------|
| `Sources/CalCLI.swift` | Main source — commands, EventKit logic, JSON output |
| `Package.swift` | SPM manifest |
| `calcli-prototype.swift` | Original interpreted script (for reference) |

## Future ideas

- MCP server wrapper for direct LLM tool integration
- Recurring event support (daily/weekly/monthly)
- Event update/edit command
- Reminder support (EventKit also handles Reminders)
- Shell completions via ArgumentParser's built-in generator
