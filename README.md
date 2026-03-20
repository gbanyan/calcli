# calcli

[English](#english) | [中文](#中文)

---

## English

A Swift command-line tool for reading and writing Apple Calendar events via EventKit. All output is structured JSON, making it ideal for scripting, automation, and LLM tool integration.

### Why calcli?

Apple Calendar has no built-in CLI. Existing tools either require AppleScript (fragile, slow) or don't support write operations. calcli provides direct EventKit access with:

- **Full CRUD** — list, add, show, and delete events
- **JSON output** — structured data, not human-formatted text
- **Date calculator** — reliable date math that avoids the errors LLMs make with weekday arithmetic
- **Calendar filtering** — query events from specific calendars
- **Unicode-friendly** — calendar names in any language work naturally (e.g., `--calendar "個人"`)

### Requirements

- macOS 14 (Sonoma) or later
- Swift 5.9+

### Install

```bash
git clone https://github.com/gbanyan/calcli.git
cd calcli
swift build -c release
cp .build/release/calcli /usr/local/bin/
```

Or install to a user-local directory:

```bash
cp .build/release/calcli ~/bin/
# Ensure ~/bin is in your PATH:
export PATH="$HOME/bin:$PATH"
```

#### Calendar Permission

On first run, macOS will prompt for calendar access. Grant it in **System Settings > Privacy & Security > Calendars**.

### Commands

#### `calcli calendars` — List all calendars

```bash
calcli calendars
```

```json
[
  {
    "allowsModify": true,
    "source": "iCloud",
    "title": "Personal",
    "type": 1
  }
]
```

#### `calcli list` — List events

```bash
# Today's events
calcli list

# Events in a date range
calcli list --from 2026-03-19 --to 2026-03-21

# Filter by calendar name
calcli list --from 2026-03-19 --to 2026-03-19 --calendar "Work"
```

| Option | Description |
|--------|-------------|
| `--from` | Start date (default: today) |
| `--to` | End date (default: today) |
| `--calendar` | Filter by calendar name |

#### `calcli add` — Create an event

```bash
# Timed event
calcli add --title "Meeting" --start "2026-03-20 09:00" --end "2026-03-20 10:00"

# All-day event on a specific calendar
calcli add --title "Day Off" --start "2026-03-21" --end "2026-03-21" --all-day --calendar "Personal"

# With location and notes
calcli add --title "Lunch" --start "2026-03-20 12:00" --end "2026-03-20 13:00" \
  --location "Cafe" --notes "Bring laptop"
```

| Option | Description |
|--------|-------------|
| `--title` | Event title (required) |
| `--start` | Start datetime (required) |
| `--end` | End datetime (required) |
| `--calendar` | Target calendar (default: system default) |
| `--location` | Event location |
| `--notes` | Event notes |
| `--all-day` | Mark as all-day event |

#### `calcli show` — Show event details

```bash
calcli show --id <eventID>
```

#### `calcli delete` — Delete an event

```bash
calcli delete --id <eventID>
```

#### `calcli date` — Date calculator

Built-in date calculation for reliable weekday lookups and date offsets. Particularly useful for LLM tool-use, where models frequently make errors with relative date arithmetic.

```bash
# Today's date and weekday
calcli date
calcli date --today

# Next occurrence of a weekday
calcli date --next thu          # Next Thursday
calcli date --next thu --skip 1 # Thursday after next
calcli date --next thu --skip 2 # Thursday in 3 weeks

# Date offset
calcli date --offset 14         # 14 days from today
calcli date --offset -3         # 3 days ago

# Calculate from a specific base date
calcli date --next mon --from 2026-04-01
calcli date --offset 7 --from 2026-04-01
```

Output includes both English and Chinese weekday names:

```json
{
  "date": "2026-03-26",
  "weekday": "thu",
  "weekday_zh": "週四",
  "days_from_today": 6
}
```

Weekday values: `mon`, `tue`, `wed`, `thu`, `fri`, `sat`, `sun`

### Date Formats

All commands accept dates in these formats:

| Format | Example | Notes |
|--------|---------|-------|
| `yyyy-MM-dd HH:mm` | `2026-03-20 09:00` | Date and time |
| `yyyy-MM-dd` | `2026-03-20` | Date only (midnight) |
| ISO 8601 | `2026-03-20T09:00:00Z` | Standard ISO format |

### JSON Output

All commands output JSON to stdout. Event objects include:

| Field | Type | Description |
|-------|------|-------------|
| `id` | string | EventKit identifier |
| `title` | string | Event title |
| `start` | string | ISO 8601 start time |
| `end` | string | ISO 8601 end time |
| `allDay` | bool | Whether it's an all-day event |
| `calendar` | string | Calendar name |
| `location` | string | Location (if set) |
| `notes` | string | Notes (if set) |
| `url` | string | URL (if set) |

### LLM Integration

calcli is designed as a tool for LLMs (Claude, GPT, etc.) to interact with Apple Calendar. Key design decisions:

- **JSON-only output** — no human formatting to parse
- **Date calculator** — offloads error-prone date math from the LLM
- **Deterministic IDs** — event IDs from `list` can be passed directly to `show` and `delete`
- **Simple flag interface** — easy for models to construct commands

Example MCP tool definition or system prompt instruction:

```
To check the user's calendar, run: calcli list --from <date> --to <date>
To add an event, run: calcli add --title "..." --start "YYYY-MM-DD HH:MM" --end "YYYY-MM-DD HH:MM"
To find a date, run: calcli date --next <weekday> or calcli date --offset <days>
```

### Architecture

- **Language**: Swift 5.9
- **Platform**: macOS 14+
- **Frameworks**: EventKit, Foundation
- **CLI parsing**: [swift-argument-parser](https://github.com/apple/swift-argument-parser)
- **Structure**: Single source file (`Sources/CalCLI.swift`) — all commands, EventKit access, and JSON serialization

### License

MIT

---

## 中文

一個用 Swift 編寫的 Apple 日曆命令列工具，透過 EventKit 框架直接讀寫日曆事件。所有輸出皆為結構化 JSON，適合腳本自動化與 LLM 工具整合。

### 為什麼選擇 calcli？

Apple 日曆沒有內建的命令列介面。現有工具大多需要 AppleScript（脆弱且緩慢），或是不支援寫入操作。calcli 提供直接的 EventKit 存取：

- **完整 CRUD** — 列出、新增、查看、刪除事件
- **JSON 輸出** — 結構化資料，非人類格式文字
- **日期計算器** — 可靠的日期運算，避免 LLM 在星期幾計算上常犯的錯誤
- **日曆篩選** — 查詢特定日曆中的事件
- **Unicode 友善** — 任何語言的日曆名稱都能正常使用（例如 `--calendar "個人"`）

### 系統需求

- macOS 14（Sonoma）或更新版本
- Swift 5.9+

### 安裝

```bash
git clone https://github.com/gbanyan/calcli.git
cd calcli
swift build -c release
cp .build/release/calcli /usr/local/bin/
```

或安裝到使用者目錄：

```bash
cp .build/release/calcli ~/bin/
# 確保 ~/bin 在 PATH 中：
export PATH="$HOME/bin:$PATH"
```

#### 日曆權限

首次執行時，macOS 會提示授予日曆存取權限。請至**系統設定 > 隱私與安全性 > 日曆**中開啟。

### 指令

#### `calcli calendars` — 列出所有日曆

```bash
calcli calendars
```

#### `calcli list` — 列出事件

```bash
# 今天的事件
calcli list

# 指定日期範圍
calcli list --from 2026-03-19 --to 2026-03-21

# 篩選特定日曆
calcli list --from 2026-03-19 --to 2026-03-19 --calendar "個人"
```

| 選項 | 說明 |
|------|------|
| `--from` | 起始日期（預設：今天）|
| `--to` | 結束日期（預設：今天）|
| `--calendar` | 依日曆名稱篩選 |

#### `calcli add` — 新增事件

```bash
# 有時間的事件
calcli add --title "會議" --start "2026-03-20 09:00" --end "2026-03-20 10:00"

# 全天事件
calcli add --title "休假" --start "2026-03-21" --end "2026-03-21" --all-day --calendar "個人"

# 附帶地點和備註
calcli add --title "午餐" --start "2026-03-20 12:00" --end "2026-03-20 13:00" \
  --location "咖啡廳" --notes "帶筆電"
```

| 選項 | 說明 |
|------|------|
| `--title` | 事件標題（必填）|
| `--start` | 開始時間（必填）|
| `--end` | 結束時間（必填）|
| `--calendar` | 目標日曆（預設：系統預設日曆）|
| `--location` | 事件地點 |
| `--notes` | 事件備註 |
| `--all-day` | 標記為全天事件 |

#### `calcli show` — 查看事件詳情

```bash
calcli show --id <事件ID>
```

#### `calcli delete` — 刪除事件

```bash
calcli delete --id <事件ID>
```

#### `calcli date` — 日期計算器

內建日期計算功能，可靠地查詢星期幾和計算日期偏移。對 LLM 工具使用特別有幫助，因為模型在相對日期計算上經常出錯。

```bash
# 今天的日期和星期
calcli date
calcli date --today

# 查詢下一個特定星期幾
calcli date --next thu          # 下週四
calcli date --next thu --skip 1 # 下下週四
calcli date --next thu --skip 2 # 三週後的週四

# 日期偏移
calcli date --offset 14         # 14 天後
calcli date --offset -3         # 3 天前

# 從指定日期開始計算
calcli date --next mon --from 2026-04-01
calcli date --offset 7 --from 2026-04-01
```

輸出包含中英文星期名稱：

```json
{
  "date": "2026-03-26",
  "weekday": "thu",
  "weekday_zh": "週四",
  "days_from_today": 6
}
```

星期值：`mon`、`tue`、`wed`、`thu`、`fri`、`sat`、`sun`

### 日期格式

所有指令接受以下日期格式：

| 格式 | 範例 | 說明 |
|------|------|------|
| `yyyy-MM-dd HH:mm` | `2026-03-20 09:00` | 日期加時間 |
| `yyyy-MM-dd` | `2026-03-20` | 僅日期（午夜）|
| ISO 8601 | `2026-03-20T09:00:00Z` | 標準 ISO 格式 |

### JSON 輸出

所有指令輸出 JSON 到標準輸出。事件物件包含：

| 欄位 | 類型 | 說明 |
|------|------|------|
| `id` | string | EventKit 識別碼 |
| `title` | string | 事件標題 |
| `start` | string | ISO 8601 開始時間 |
| `end` | string | ISO 8601 結束時間 |
| `allDay` | bool | 是否為全天事件 |
| `calendar` | string | 日曆名稱 |
| `location` | string | 地點（如有設定）|
| `notes` | string | 備註（如有設定）|
| `url` | string | 網址（如有設定）|

### LLM 整合

calcli 設計為 LLM（Claude、GPT 等）與 Apple 日曆互動的工具。主要設計決策：

- **純 JSON 輸出** — 無需解析人類格式
- **日期計算器** — 將容易出錯的日期運算從 LLM 卸載
- **確定性 ID** — `list` 回傳的事件 ID 可直接傳給 `show` 和 `delete`
- **簡單旗標介面** — 方便模型建構指令

### 架構

- **語言**：Swift 5.9
- **平台**：macOS 14+
- **框架**：EventKit、Foundation
- **CLI 解析**：[swift-argument-parser](https://github.com/apple/swift-argument-parser)
- **結構**：單一原始碼檔案（`Sources/CalCLI.swift`）— 所有指令、EventKit 存取、JSON 序列化

### 授權

MIT
