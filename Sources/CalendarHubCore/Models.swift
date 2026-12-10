import Foundation

/// Where a source calendar's events come from.
public enum SourceKind: Codable, Hashable, Sendable {
    /// A calendar Calendar.app already knows about (Google, Exchange, iCloud, or a
    /// subscribed calendar link). Identified by `EKCalendar.calendarIdentifier`.
    case eventKit(calendarID: String)
    /// An Outlook / Microsoft 365 calendar read through the built-in browser window.
    case outlookWeb
    /// A Google Calendar read through the built-in browser window, from its iCalendar export.
    case googleWeb

    /// Read through the built-in browser window, signed in there: Outlook or Google on the web.
    public var isWeb: Bool { self == .outlookWeb || self == .googleWeb }
}

/// What the main calendar's events are shown as inside a secondary calendar.
public enum BusyStyle: String, Codable, Hashable, Sendable, CaseIterable {
    case busy
    case outOfOffice

    /// The copy's title. Like the copy itself, it carries no detail of the original event.
    public var title: String {
        switch self {
        case .busy: "Busy"
        case .outOfOffice: "Out of office"
        }
    }
}

/// One secondary calendar the user wants copied into the target calendar.
public struct SourceConfig: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var kind: SourceKind
    /// The source calendar's name, shown in brackets at the start of every copied title,
    /// e.g. `[Calendar A] Standup`, unless `copyPrefix` says otherwise. For Calendar.app
    /// sources the app keeps it in step with the calendar's current name; for Outlook web
    /// sources the user types it.
    public var calendarName: String
    /// What a Calendar.app source's copies are prefixed with instead of the calendar's name,
    /// typed in Settings: a calendar named after its account's address can't always be
    /// renamed. `nil` uses `calendarName`, as do Outlook web sources, whose name is typed
    /// already.
    public var copyPrefix: String?
    /// What the user calls an Outlook web source, asked for when it's added; Outlook doesn't
    /// say. `nil` for sources added before it was asked for, and for Calendar.app sources,
    /// which go by the calendar's own name.
    public var name: String?
    /// When on, copies are titled `[Calendar A] Busy` instead of using the meeting name.
    public var hideMeetingName: Bool
    public var isEnabled: Bool
    /// While syncing both ways, events in the main calendar are also added to this secondary
    /// calendar as plain "Busy" or "Out of office" events with no other details. Only possible
    /// for calendars that can be edited.
    public var showBusyInSecondary: Bool
    /// What those events say: "Busy" or "Out of office".
    public var busyStyle: BusyStyle
    /// When on, copies also get the meeting's location and description. Ignored while
    /// `hideMeetingName` is on, so hidden meetings don't leak through their details.
    public var copyDetails: Bool
    /// When on, copies get the meeting's join link (Teams, Zoom, …), so Join works from the main
    /// calendar. Off, nothing but the calendar's name and the time reaches the main calendar
    /// when meeting names are hidden too: a Teams link names the organization and the
    /// organizer, and a Zoom link can carry the passcode.
    public var copyMeetingLink: Bool
    /// When off, only meetings you accepted are copied (see `SourceEvent.isAccepted`), not ones
    /// you haven't answered, accepted tentatively or declined.
    public var copyUnaccepted: Bool
    /// How often this calendar is read, in minutes. `nil` uses the app-wide interval.
    public var intervalMinutes: Int?
    /// While it shows the main calendar as Busy, the Busy blocks of a day that reached the
    /// meeting limit are shown here too (see `MeetingLimit`). The main calendar always has them.
    public var marksFullDays: Bool
    /// The color the menu, the alert and Settings show this calendar in, as `#RRGGBB`. `nil`
    /// uses Calendar.app's color, or for Outlook on the web and calendar links one picked
    /// for it.
    public var color: String?

    // `showBusyInSecondary` keeps the key older versions saved it under.
    enum CodingKeys: String, CodingKey {
        case id, kind, calendarName, name, hideMeetingName, isEnabled
        case showBusyInSecondary = "showBusyInClient"
        case busyStyle, copyDetails, copyMeetingLink, copyUnaccepted, intervalMinutes, marksFullDays, color
        case copyPrefix
    }

    /// The name in the brackets of every copy's title: the prefix typed for the calendar, or
    /// the calendar's name without one. Empty for a calendar whose copies have no prefix.
    public var prefixName: String {
        let typed = copyPrefix?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return typed.isEmpty ? calendarName.trimmingCharacters(in: .whitespacesAndNewlines) : typed
    }

    public init(
        id: UUID = UUID(),
        kind: SourceKind,
        calendarName: String,
        name: String? = nil,
        hideMeetingName: Bool = false,
        isEnabled: Bool = true,
        showBusyInSecondary: Bool = false,
        busyStyle: BusyStyle = .busy,
        copyDetails: Bool = false,
        copyMeetingLink: Bool = true,
        copyUnaccepted: Bool = true,
        intervalMinutes: Int? = nil,
        marksFullDays: Bool = false,
        color: String? = nil,
        copyPrefix: String? = nil
    ) {
        self.id = id
        self.kind = kind
        self.calendarName = calendarName
        self.name = name
        self.hideMeetingName = hideMeetingName
        self.isEnabled = isEnabled
        self.showBusyInSecondary = showBusyInSecondary
        self.busyStyle = busyStyle
        self.copyDetails = copyDetails
        self.copyMeetingLink = copyMeetingLink
        self.copyUnaccepted = copyUnaccepted
        self.intervalMinutes = intervalMinutes
        self.marksFullDays = marksFullDays
        self.color = color
        self.copyPrefix = copyPrefix
    }

    // Settings saved by older versions don't have every key yet.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decode(SourceKind.self, forKey: .kind)
        calendarName = try c.decode(String.self, forKey: .calendarName)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        hideMeetingName = try c.decodeIfPresent(Bool.self, forKey: .hideMeetingName) ?? false
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        showBusyInSecondary = try c.decodeIfPresent(Bool.self, forKey: .showBusyInSecondary) ?? false
        busyStyle = try c.decodeIfPresent(BusyStyle.self, forKey: .busyStyle) ?? .busy
        copyDetails = try c.decodeIfPresent(Bool.self, forKey: .copyDetails) ?? false
        copyMeetingLink = try c.decodeIfPresent(Bool.self, forKey: .copyMeetingLink) ?? true
        copyUnaccepted = try c.decodeIfPresent(Bool.self, forKey: .copyUnaccepted) ?? true
        intervalMinutes = try c.decodeIfPresent(Int.self, forKey: .intervalMinutes)
        marksFullDays = try c.decodeIfPresent(Bool.self, forKey: .marksFullDays) ?? false
        color = try c.decodeIfPresent(String.self, forKey: .color).flatMap(HexColor.init)?.hex
        copyPrefix = try c.decodeIfPresent(String.self, forKey: .copyPrefix)
    }
}

/// A color saved as `#RRGGBB`, as a secondary calendar's chosen color is.
public struct HexColor: Hashable, Sendable {
    /// Red, green and blue, each from 0 to 1.
    public let red: Double
    public let green: Double
    public let blue: Double

    /// Out-of-range components are clamped.
    public init(red: Double, green: Double, blue: Double) {
        func clamp(_ value: Double) -> Double { value.isFinite ? min(max(value, 0), 1) : 0 }
        self.red = clamp(red)
        self.green = clamp(green)
        self.blue = clamp(blue)
    }

    /// Reads `#RRGGBB` or `RRGGBB`, in either case. Nil for anything else.
    public init?(_ text: String) {
        var digits = Substring(text.trimmingCharacters(in: .whitespaces))
        if digits.hasPrefix("#") { digits = digits.dropFirst() }
        guard digits.count == 6, digits.allSatisfy(\.isHexDigit), let value = UInt32(digits, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }

    /// `#RRGGBB`, upper case.
    public var hex: String {
        func byte(_ value: Double) -> Int { Int((value * 255).rounded()) }
        return String(format: "#%02X%02X%02X", byte(red), byte(green), byte(blue))
    }
}

/// Settings that apply to every source.
public struct SyncOptions: Codable, Hashable, Sendable {
    public var daysAhead: Int
    public var skipDeclined: Bool
    public var skipAllDay: Bool
    /// Skip secondary-calendar events shown as "Out of office" (holidays, leave), so they don't block the
    /// main calendar.
    public var skipOutOfOffice: Bool
    /// A sync that adds or moves a copy onto another meeting in the main calendar says so, in
    /// the menu and in a notification. Meetings that already overlapped aren't reported. Off
    /// until turned on.
    public var warnsAboutOverlaps: Bool

    // The warning was on by default up to 2.1.12, and every version saved it, so it's kept
    // under a new key: a saved "on" from then isn't a choice the user made.
    enum CodingKeys: String, CodingKey {
        case daysAhead, skipDeclined, skipAllDay, skipOutOfOffice
        case warnsAboutOverlaps = "warnsAboutSyncOverlaps"
    }

    public init(daysAhead: Int = 5, skipDeclined: Bool = true, skipAllDay: Bool = false, skipOutOfOffice: Bool = true,
                warnsAboutOverlaps: Bool = false) {
        self.daysAhead = daysAhead
        self.skipDeclined = skipDeclined
        self.skipAllDay = skipAllDay
        self.skipOutOfOffice = skipOutOfOffice
        self.warnsAboutOverlaps = warnsAboutOverlaps
    }

    // Settings saved by older versions don't have every key yet.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = SyncOptions()
        daysAhead = try c.decodeIfPresent(Int.self, forKey: .daysAhead) ?? defaults.daysAhead
        skipDeclined = try c.decodeIfPresent(Bool.self, forKey: .skipDeclined) ?? defaults.skipDeclined
        skipAllDay = try c.decodeIfPresent(Bool.self, forKey: .skipAllDay) ?? defaults.skipAllDay
        skipOutOfOffice = try c.decodeIfPresent(Bool.self, forKey: .skipOutOfOffice) ?? defaults.skipOutOfOffice
        warnsAboutOverlaps = try c.decodeIfPresent(Bool.self, forKey: .warnsAboutOverlaps) ?? defaults.warnsAboutOverlaps
    }
}

/// What the menu bar icon shows next to it: today's date while the menu calendar is on, and
/// the next meeting when it's close.
public struct MenuBarOptions: Codable, Hashable, Sendable {
    public var showsWeekday: Bool
    /// Within 15 minutes of a meeting, and while it runs, its title and the minutes left.
    public var showsNextMeeting: Bool
    /// A bar under the meeting's title that fills as the meeting runs. Only with `showsNextMeeting`.
    public var showsMeetingProgress: Bool

    public init(showsWeekday: Bool = false, showsNextMeeting: Bool = false, showsMeetingProgress: Bool = false) {
        self.showsWeekday = showsWeekday
        self.showsNextMeeting = showsNextMeeting
        self.showsMeetingProgress = showsMeetingProgress
    }

    /// Whether the menu bar draws the progress bar: it hangs off the meeting's title.
    public var drawsMeetingProgress: Bool { showsNextMeeting && showsMeetingProgress }

    // Settings saved by older versions don't have every key yet.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        showsWeekday = try c.decodeIfPresent(Bool.self, forKey: .showsWeekday) ?? false
        showsNextMeeting = try c.decodeIfPresent(Bool.self, forKey: .showsNextMeeting) ?? false
        showsMeetingProgress = try c.decodeIfPresent(Bool.self, forKey: .showsMeetingProgress) ?? false
    }
}

/// A working day, from `start` to `end`, in minutes after midnight. 9:00 to 17:00 unless set.
public struct WorkingHours: Codable, Hashable, Sendable {
    public var start: Int
    public var end: Int

    public init(start: Int = 9 * 60, end: Int = 17 * 60) {
        self.start = start
        self.end = end
    }

    /// Its length in hours; none if the end isn't after the start.
    public var hours: Double { Double(max(end - start, 0)) / 60 }

    /// The working hours on `day`'s date, or nil if there are none.
    public func interval(on day: Date, calendar: Calendar) -> DateInterval? {
        let midnight = calendar.startOfDay(for: day)
        guard end > start,
              let from = calendar.date(byAdding: .minute, value: start, to: midnight),
              let to = calendar.date(byAdding: .minute, value: end, to: midnight) else { return nil }
        return DateInterval(start: from, end: to)
    }

    /// "9:00", "17:30", for `start` or `end`.
    public static func text(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }
}

/// How the menu's month view lays out a week, and how its event lists are colored.
public struct MenuCalendarOptions: Codable, Hashable, Sendable {
    public enum WeekStart: String, Codable, CaseIterable, Sendable {
        /// Whatever macOS uses for the current region.
        case system, sunday, monday
    }

    public var weekStart: WeekStart
    public var showsWeekends: Bool
    /// All-day events get a stronger background than timed ones.
    public var shadesAllDay: Bool
    /// Each event is tinted with the color of the calendar it was copied from.
    public var colorsByCalendar: Bool
    /// A day's morning and afternoon events sit in blocks of their own color.
    public var shadesTimeOfDay: Bool
    /// The menu gets a Stats view with the hours spent in meetings.
    public var showsMeetingStats: Bool
    /// The working day Meeting Stats measures against, on weekdays.
    public var workingHours: WorkingHours

    public init(weekStart: WeekStart = .system, showsWeekends: Bool = true, shadesAllDay: Bool = true,
                colorsByCalendar: Bool = true, shadesTimeOfDay: Bool = true, showsMeetingStats: Bool = false,
                workingHours: WorkingHours = WorkingHours()) {
        self.weekStart = weekStart
        self.showsWeekends = showsWeekends
        self.shadesAllDay = shadesAllDay
        self.colorsByCalendar = colorsByCalendar
        self.shadesTimeOfDay = shadesTimeOfDay
        self.showsMeetingStats = showsMeetingStats
        self.workingHours = workingHours
    }

    // Settings saved by older versions don't have every key yet.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        weekStart = try c.decodeIfPresent(WeekStart.self, forKey: .weekStart) ?? .system
        showsWeekends = try c.decodeIfPresent(Bool.self, forKey: .showsWeekends) ?? true
        shadesAllDay = try c.decodeIfPresent(Bool.self, forKey: .shadesAllDay) ?? true
        colorsByCalendar = try c.decodeIfPresent(Bool.self, forKey: .colorsByCalendar) ?? true
        shadesTimeOfDay = try c.decodeIfPresent(Bool.self, forKey: .shadesTimeOfDay) ?? true
        showsMeetingStats = try c.decodeIfPresent(Bool.self, forKey: .showsMeetingStats) ?? false
        workingHours = try c.decodeIfPresent(WorkingHours.self, forKey: .workingHours) ?? WorkingHours()
    }

    /// `calendar` with its first weekday set to the chosen one.
    public func applied(to calendar: Calendar) -> Calendar {
        var calendar = calendar
        switch weekStart {
        case .system: break
        case .sunday: calendar.firstWeekday = 1
        case .monday: calendar.firstWeekday = 2
        }
        return calendar
    }
}

/// A single meeting occurrence read from a source, independent of where it came from.
public struct SourceEvent: Hashable, Sendable {
    /// Stable per occurrence: stays the same when the meeting is moved, so the copy is
    /// updated rather than deleted and recreated.
    public var key: String
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    public var timeZone: TimeZone?
    public var isDeclined: Bool
    /// An invitation not answered yet, or accepted tentatively.
    public var isUnconfirmed: Bool
    public var isCancelled: Bool
    /// Shown as "Out of office" in the source calendar.
    public var isOutOfOffice: Bool
    public var meetingURL: URL?
    /// Notes (description) of the source event, as plain text. Used to recognise events this
    /// app created (so two-way syncing doesn't loop), and copied when the source asks for details.
    public var notes: String?
    public var location: String?
    /// The invitation's own id (iCalendar UID), shared by the copies of one invitation in
    /// different calendars when their servers agree on it. Used to recognise the same meeting
    /// in two calendars (see `SameInvite`). Nil when the calendar doesn't say.
    public var inviteID: String?

    /// Accepted, or not an invitation at all: your own events and the ones you organise.
    public var isAccepted: Bool { !isDeclined && !isUnconfirmed }

    /// Whether `title` starts the way Exchange retitles a meeting its organizer cancelled:
    /// "Canceled: Standup". The meeting stays in the attendee's calendar like that, and
    /// neither Outlook on the web's week view nor Calendar.app always says it's cancelled.
    /// The word is in the organizer's language, so the common ones are known; French puts a
    /// space before the colon.
    public static func isCancelledTitle(_ title: String) -> Bool {
        guard let colon = title.firstIndex(of: ":") else { return false }
        let word = title[..<colon]
            .trimmingCharacters(in: .whitespaces)
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return cancelledWords.contains(word)
    }

    private static let cancelledWords: Set<String> = [
        "canceled", "cancelled", // English
        "cancelado", "cancelada", // Portuguese, Spanish
        "annule", "annulee", // French
        "abgesagt", // German
        "annullato", "annullata", // Italian
        "geannuleerd", // Dutch
    ]

    public init(
        key: String,
        title: String,
        start: Date,
        end: Date,
        isAllDay: Bool = false,
        timeZone: TimeZone? = nil,
        isDeclined: Bool = false,
        isUnconfirmed: Bool = false,
        isCancelled: Bool = false,
        isOutOfOffice: Bool = false,
        meetingURL: URL? = nil,
        notes: String? = nil,
        location: String? = nil,
        inviteID: String? = nil
    ) {
        self.key = key
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.timeZone = timeZone
        self.isDeclined = isDeclined
        self.isUnconfirmed = isUnconfirmed
        self.isCancelled = isCancelled
        self.isOutOfOffice = isOutOfOffice
        self.meetingURL = meetingURL
        self.notes = notes
        self.location = location
        self.inviteID = inviteID
    }
}

/// What a copy in the target calendar, or a Busy event in a secondary calendar, should look like.
public struct CopySpec: Hashable, Sendable {
    /// The hidden tag at the end of a copy's notes. A Busy event has `CopyFormatter.busyMarker`
    /// instead, which stands for the token in its description and isn't written itself.
    public var marker: CopyMarker?
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    public var timeZone: TimeZone?
    public var url: URL?
    public var notes: String
    public var location: String?
    /// Saved with "Out of office" availability where the calendar supports it, "Busy" otherwise.
    public var isOutOfOffice: Bool

    public init(marker: CopyMarker?, title: String, start: Date, end: Date, isAllDay: Bool,
                timeZone: TimeZone?, url: URL?, notes: String, location: String? = nil,
                isOutOfOffice: Bool = false) {
        self.marker = marker
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.timeZone = timeZone
        self.url = url
        self.notes = notes
        self.location = location
        self.isOutOfOffice = isOutOfOffice
    }
}

/// A copy that already exists in the target calendar, or a Busy event in a secondary calendar.
public struct ExistingCopy: Hashable, Sendable {
    /// `EKEvent.eventIdentifier`, used to update or delete it.
    public var eventID: String
    /// Nil for a Busy event, unless an older version made it.
    public var marker: CopyMarker?
    public var title: String
    public var start: Date
    public var end: Date
    public var isAllDay: Bool
    public var url: URL?
    public var notes: String
    public var location: String?
    /// Whether it has alerts. Busy events are saved without any, but a calendar may have added
    /// its default alerts to ones saved by older versions.
    public var hasAlerts: Bool

    public init(eventID: String, marker: CopyMarker?, title: String, start: Date, end: Date,
                isAllDay: Bool, url: URL?, notes: String, location: String? = nil, hasAlerts: Bool = false) {
        self.eventID = eventID
        self.marker = marker
        self.title = title
        self.start = start
        self.end = end
        self.isAllDay = isAllDay
        self.url = url
        self.notes = notes
        self.location = location
        self.hasAlerts = hasAlerts
    }
}

/// The result of reading one source.
public enum SourceFetchResult: Sendable {
    case success([SourceEvent])
    /// The source couldn't be read (signed out, network, permission). Copies from it are
    /// left untouched rather than deleted.
    case failure(String)
}
