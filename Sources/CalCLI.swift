import ArgumentParser
import EventKit
import Foundation

@main
struct CalCLI: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "calcli",
        abstract: "CLI tool for Apple Calendar via EventKit",
        subcommands: [
            Calendars.self,
            ListEvents.self,
            AddEvent.self,
            ShowEvent.self,
            DeleteEvent.self,
        ]
    )
}

// MARK: - Shared

let store = EKEventStore()

let dateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm"
    f.locale = Locale(identifier: "en_US_POSIX")
    return f
}()

let dateOnlyFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd"
    f.locale = Locale(identifier: "en_US_POSIX")
    return f
}()

let isoFormatter: ISO8601DateFormatter = {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    return f
}()

func requestAccess() throws {
    let semaphore = DispatchSemaphore(value: 0)
    var accessError: Error?
    var granted = false

    store.requestFullAccessToEvents { g, e in
        granted = g
        accessError = e
        semaphore.signal()
    }
    semaphore.wait()

    if let err = accessError { throw err }
    guard granted else {
        throw CalCLIError.accessDenied
    }
}

enum CalCLIError: Error, CustomStringConvertible {
    case accessDenied
    case invalidDate(String)
    case eventNotFound(String)
    case saveFailed(String)
    case deleteFailed(String)

    var description: String {
        switch self {
        case .accessDenied:
            return "Calendar access denied. Grant in System Settings > Privacy & Security > Calendars."
        case .invalidDate(let s):
            return "Invalid date: \(s). Use yyyy-MM-dd or 'yyyy-MM-dd HH:mm'."
        case .eventNotFound(let id):
            return "Event not found: \(id)"
        case .saveFailed(let msg):
            return "Failed to save: \(msg)"
        case .deleteFailed(let msg):
            return "Failed to delete: \(msg)"
        }
    }
}

func parseDate(_ str: String) -> Date? {
    if let d = dateFormatter.date(from: str) { return d }
    if let d = dateOnlyFormatter.date(from: str) { return d }
    if let d = isoFormatter.date(from: str) { return d }
    return nil
}

func findCalendar(named name: String) -> EKCalendar? {
    store.calendars(for: .event).first { $0.title.lowercased() == name.lowercased() }
}

func eventToDict(_ event: EKEvent) -> [String: Any] {
    var dict: [String: Any] = [
        "id": event.eventIdentifier ?? "",
        "title": event.title ?? "",
        "start": isoFormatter.string(from: event.startDate),
        "end": isoFormatter.string(from: event.endDate),
        "allDay": event.isAllDay,
        "calendar": event.calendar.title,
    ]
    if let location = event.location, !location.isEmpty { dict["location"] = location }
    if let notes = event.notes, !notes.isEmpty { dict["notes"] = notes }
    if let url = event.url { dict["url"] = url.absoluteString }
    return dict
}

func printJSON(_ value: Any) {
    if let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]),
       let str = String(data: data, encoding: .utf8)
    {
        print(str)
    }
}

// MARK: - Commands

struct Calendars: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "List all calendars")

    func run() throws {
        try requestAccess()
        let calendars = store.calendars(for: .event)
        let result = calendars.map { cal -> [String: Any] in
            [
                "title": cal.title,
                "type": cal.type.rawValue,
                "source": cal.source.title,
                "allowsModify": cal.allowsContentModifications,
            ]
        }
        printJSON(result)
    }
}

struct ListEvents: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "list", abstract: "List events in a date range")

    @Option(name: .long, help: "Start date (yyyy-MM-dd or 'yyyy-MM-dd HH:mm')")
    var from: String?

    @Option(name: .long, help: "End date (yyyy-MM-dd or 'yyyy-MM-dd HH:mm')")
    var to: String?

    @Option(name: .long, help: "Filter by calendar name")
    var calendar: String?

    func run() throws {
        try requestAccess()

        let today = dateOnlyFormatter.string(from: Date())
        let fromStr = from ?? today
        let toStr = to ?? today

        guard let startDate = parseDate(fromStr.count <= 10 ? fromStr + " 00:00" : fromStr) else {
            throw CalCLIError.invalidDate(fromStr)
        }
        guard let endDate = parseDate(toStr.count <= 10 ? toStr + " 23:59" : toStr) else {
            throw CalCLIError.invalidDate(toStr)
        }

        var calendars: [EKCalendar]? = nil
        if let calName = calendar, let cal = findCalendar(named: calName) {
            calendars = [cal]
        }

        let predicate = store.predicateForEvents(withStart: startDate, end: endDate, calendars: calendars)
        let events = store.events(matching: predicate)
        printJSON(events.map { eventToDict($0) })
    }
}

struct AddEvent: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "add", abstract: "Add a new event")

    @Option(name: .long, help: "Event title")
    var title: String

    @Option(name: .long, help: "Start datetime ('yyyy-MM-dd HH:mm')")
    var start: String

    @Option(name: .long, help: "End datetime ('yyyy-MM-dd HH:mm')")
    var end: String

    @Option(name: .long, help: "Calendar name")
    var calendar: String?

    @Option(name: .long, help: "Location")
    var location: String?

    @Option(name: .long, help: "Notes")
    var notes: String?

    @Flag(name: .long, help: "Mark as all-day event")
    var allDay: Bool = false

    func run() throws {
        try requestAccess()

        guard let startDate = parseDate(start) else { throw CalCLIError.invalidDate(start) }
        guard let endDate = parseDate(end) else { throw CalCLIError.invalidDate(end) }

        let event = EKEvent(eventStore: store)
        event.title = title
        event.startDate = startDate
        event.endDate = endDate
        event.isAllDay = allDay

        if let calName = calendar, let cal = findCalendar(named: calName) {
            event.calendar = cal
        } else {
            event.calendar = store.defaultCalendarForNewEvents
        }

        if let loc = location { event.location = loc }
        if let n = notes { event.notes = n }

        do {
            try store.save(event, span: .thisEvent)
            printJSON([
                "status": "created",
                "id": event.eventIdentifier ?? "",
                "title": event.title ?? "",
                "calendar": event.calendar.title,
            ])
        } catch {
            throw CalCLIError.saveFailed(error.localizedDescription)
        }
    }
}

struct ShowEvent: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "show", abstract: "Show event details")

    @Option(name: .long, help: "Event ID")
    var id: String

    func run() throws {
        try requestAccess()
        guard let event = store.event(withIdentifier: id) else {
            throw CalCLIError.eventNotFound(id)
        }
        printJSON(eventToDict(event))
    }
}

struct DeleteEvent: ParsableCommand {
    static let configuration = CommandConfiguration(commandName: "delete", abstract: "Delete an event")

    @Option(name: .long, help: "Event ID")
    var id: String

    func run() throws {
        try requestAccess()
        guard let event = store.event(withIdentifier: id) else {
            throw CalCLIError.eventNotFound(id)
        }
        do {
            try store.remove(event, span: .thisEvent)
            printJSON(["status": "deleted", "id": id])
        } catch {
            throw CalCLIError.deleteFailed(error.localizedDescription)
        }
    }
}
