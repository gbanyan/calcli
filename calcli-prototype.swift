#!/usr/bin/env swift

import EventKit
import Foundation

// MARK: - Helpers

let store = EKEventStore()
let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm"
    f.locale = Locale(identifier: "en_US_POSIX")
    return f
}()

let isoFormatter: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    return f
}()

func requestAccess() async throws {
    let granted = try await store.requestFullAccessToEvents()
    guard granted else {
        printError("Calendar access denied. Grant access in System Settings > Privacy & Security > Calendars.")
        exit(1)
    }
}

func printJSON(_ value: Any) {
    if let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]),
       let str = String(data: data, encoding: .utf8) {
        print(str)
    }
}

func printError(_ msg: String) {
    fputs("{\"error\": \"\(msg)\"}\n", stderr)
}

func eventToDict(_ event: EKEvent) -> [String: Any] {
    var dict: [String: Any] = [
        "id": event.eventIdentifier ?? "",
        "title": event.title ?? "",
        "start": isoFormatter.string(from: event.startDate),
        "end": isoFormatter.string(from: event.endDate),
        "allDay": event.isAllDay,
        "calendar": event.calendar.title
    ]
    if let location = event.location, !location.isEmpty {
        dict["location"] = location
    }
    if let notes = event.notes, !notes.isEmpty {
        dict["notes"] = notes
    }
    if let url = event.url {
        dict["url"] = url.absoluteString
    }
    return dict
}

func parseDate(_ str: String) -> Date? {
    // Try "yyyy-MM-dd HH:mm" first
    if let d = dateFormatter.date(from: str) { return d }
    // Try date-only "yyyy-MM-dd" (set to midnight)
    let dateOnly = DateFormatter()
    dateOnly.dateFormat = "yyyy-MM-dd"
    dateOnly.locale = Locale(identifier: "en_US_POSIX")
    if let d = dateOnly.date(from: str) { return d }
    // Try ISO8601
    if let d = isoFormatter.date(from: str) { return d }
    return nil
}

func findCalendar(named name: String) -> EKCalendar? {
    let calendars = store.calendars(for: .event)
    return calendars.first { $0.title.lowercased() == name.lowercased() }
}

// MARK: - Commands

func listCalendars() {
    let calendars = store.calendars(for: .event)
    let result = calendars.map { cal -> [String: Any] in
        [
            "title": cal.title,
            "type": cal.type.rawValue,
            "source": cal.source.title,
            "color": cal.cgColor?.components?.prefix(3).map { Int($0 * 255) } as Any,
            "allowsModify": cal.allowsContentModifications
        ]
    }
    printJSON(result)
}

func listEvents(from startStr: String, to endStr: String, calendar: String?) {
    guard let startDate = parseDate(startStr) else {
        printError("Invalid start date: \(startStr)")
        exit(1)
    }
    guard let endDate = parseDate(endStr) else {
        printError("Invalid end date: \(endStr)")
        exit(1)
    }

    var calendars: [EKCalendar]? = nil
    if let calName = calendar, let cal = findCalendar(named: calName) {
        calendars = [cal]
    }

    let predicate = store.predicateForEvents(withStart: startDate, end: endDate, calendars: calendars)
    let events = store.events(matching: predicate)
    let result = events.map { eventToDict($0) }
    printJSON(result)
}

func addEvent(title: String, start startStr: String, end endStr: String, calendar calName: String?, location: String?, notes: String?, allDay: Bool) {
    guard let startDate = parseDate(startStr) else {
        printError("Invalid start date: \(startStr)")
        exit(1)
    }
    guard let endDate = parseDate(endStr) else {
        printError("Invalid end date: \(endStr)")
        exit(1)
    }

    let event = EKEvent(eventStore: store)
    event.title = title
    event.startDate = startDate
    event.endDate = endDate
    event.isAllDay = allDay

    if let calName = calName, let cal = findCalendar(named: calName) {
        event.calendar = cal
    } else {
        event.calendar = store.defaultCalendarForNewEvents
    }

    if let location = location { event.location = location }
    if let notes = notes { event.notes = notes }

    do {
        try store.save(event, span: .thisEvent)
        printJSON([
            "status": "created",
            "id": event.eventIdentifier ?? "",
            "title": event.title ?? "",
            "calendar": event.calendar.title
        ])
    } catch {
        printError("Failed to save event: \(error.localizedDescription)")
        exit(1)
    }
}

func deleteEvent(id: String) {
    guard let event = store.event(withIdentifier: id) else {
        printError("Event not found: \(id)")
        exit(1)
    }
    do {
        try store.remove(event, span: .thisEvent)
        printJSON(["status": "deleted", "id": id])
    } catch {
        printError("Failed to delete event: \(error.localizedDescription)")
        exit(1)
    }
}

func showEvent(id: String) {
    guard let event = store.event(withIdentifier: id) else {
        printError("Event not found: \(id)")
        exit(1)
    }
    printJSON(eventToDict(event))
}

// MARK: - Argument Parsing

func printUsage() {
    print("""
    Usage: calcli <command> [options]

    Commands:
      calendars                          List all calendars
      list --from <date> --to <date>     List events in date range
           [--calendar <name>]
      add --title <title>                Add a new event
          --start <datetime>
          --end <datetime>
          [--calendar <name>]
          [--location <location>]
          [--notes <notes>]
          [--all-day]
      show --id <eventID>                Show event details
      delete --id <eventID>              Delete an event

    Date formats:
      yyyy-MM-dd HH:mm    (e.g., 2026-03-20 09:00)
      yyyy-MM-dd           (e.g., 2026-03-20, midnight)
    """)
}

func getArg(_ args: [String], flag: String) -> String? {
    guard let idx = args.firstIndex(of: flag), idx + 1 < args.count else { return nil }
    return args[idx + 1]
}

func hasFlag(_ args: [String], flag: String) -> Bool {
    args.contains(flag)
}

// MARK: - Main

let args = Array(CommandLine.arguments.dropFirst())

guard let command = args.first else {
    printUsage()
    exit(0)
}

// Run async for EventKit access request
let semaphore = DispatchSemaphore(value: 0)

Task {
    do {
        try await requestAccess()

        switch command {
        case "calendars":
            listCalendars()

        case "list":
            let today = dateFormatter.string(from: Date()).components(separatedBy: " ").first!
            let fromStr = getArg(args, flag: "--from") ?? today
            let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
            let toStr = getArg(args, flag: "--to") ?? dateFormatter.string(from: tomorrow).components(separatedBy: " ").first!
            let calendar = getArg(args, flag: "--calendar")
            listEvents(from: fromStr + " 00:00", to: toStr + " 23:59", calendar: calendar)

        case "add":
            guard let title = getArg(args, flag: "--title") else {
                printError("--title is required")
                exit(1)
            }
            guard let start = getArg(args, flag: "--start") else {
                printError("--start is required")
                exit(1)
            }
            guard let end = getArg(args, flag: "--end") else {
                printError("--end is required")
                exit(1)
            }
            let calendar = getArg(args, flag: "--calendar")
            let location = getArg(args, flag: "--location")
            let notes = getArg(args, flag: "--notes")
            let allDay = hasFlag(args, flag: "--all-day")
            addEvent(title: title, start: start, end: end, calendar: calendar, location: location, notes: notes, allDay: allDay)

        case "show":
            guard let id = getArg(args, flag: "--id") else {
                printError("--id is required")
                exit(1)
            }
            showEvent(id: id)

        case "delete":
            guard let id = getArg(args, flag: "--id") else {
                printError("--id is required")
                exit(1)
            }
            deleteEvent(id: id)

        case "help", "--help", "-h":
            printUsage()

        default:
            printError("Unknown command: \(command)")
            printUsage()
            exit(1)
        }
    } catch {
        printError("Access error: \(error.localizedDescription)")
        exit(1)
    }
    semaphore.signal()
}

semaphore.wait()
