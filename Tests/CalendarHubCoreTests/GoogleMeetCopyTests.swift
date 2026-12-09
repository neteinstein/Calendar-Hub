import XCTest
@testable import CalendarHubCore

/// A Google main calendar may give a copy a Google Meet of its own, with a link that isn't
/// the meeting's, and adds its block about it to the copy's description. It does so for a copy
/// whose description has a `https://meet.google.com/…` link, so copies write it differently.
final class GoogleMeetCopyTests: XCTestCase {
    let source = SourceConfig(kind: .eventKit(calendarID: "secondary-cal"), calendarName: "Calendar A")
    let base = Date(timeIntervalSince1970: 1_800_000_000)
    let meetingLink = URL(string: "https://meet.google.com/abc-defg-hij")!
    let googlesOwnLink = "https://meet.google.com/zzz-yyyy-xxx"
    let delimiter = "-::~:~::~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~:~::~:~::-"

    func googleBlock(_ link: String) -> String {
        """
        \(delimiter)
        Join with Google Meet: \(link)
        Learn more about Meet at: https://support.google.com/a/users/answer/9282720

        Please do not edit this section.
        \(delimiter)
        """
    }

    func sourceEvent(notes: String? = nil) -> SourceEvent {
        SourceEvent(key: "1", title: "Sprint planning", start: base, end: base + 3600,
                    meetingURL: meetingLink, notes: notes)
    }

    func testJoinLinkIsTheCopiedOneNotGooglesOwnMeet() {
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        let stored = spec.notes + "\n\n" + googleBlock(googlesOwnLink)
        XCTAssertEqual(CopyFormatter.joinLink(in: stored), meetingLink)
        // Google may also put its block first.
        XCTAssertEqual(CopyFormatter.joinLink(in: googleBlock(googlesOwnLink) + "\n" + spec.notes), meetingLink)
    }

    func testJoinLinkReadsHTMLNotes() {
        let html = "Join: <a href=\"\(meetingLink)\">\(meetingLink)</a><br><br>Copied by Calendar Hub."
        XCTAssertEqual(CopyFormatter.joinLink(in: html), meetingLink)
    }

    func testNoJoinLinkWithoutAJoinLine() {
        XCTAssertNil(CopyFormatter.joinLink(in: "Copied by Calendar Hub.\n\n" + googleBlock(googlesOwnLink)))
        XCTAssertNil(CopyFormatter.joinLink(in: "Agenda\nJoin: \(meetingLink)"))
        XCTAssertNil(CopyFormatter.joinLink(in: nil))
    }

    func testCopyWithGooglesBlockAddedIsNotRewritten() {
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        let notes = spec.notes + "\n\n" + googleBlock(googlesOwnLink)
        let copy = ExistingCopy(eventID: "c", marker: spec.marker, title: spec.title, start: spec.start, end: spec.end,
                                isAllDay: false, url: CopyFormatter.joinLink(in: notes), notes: notes, location: nil)
        XCTAssertFalse(SyncPlanner.needsUpdate(copy, to: spec, calendar: .current))
    }

    func testSourcesGoogleBlockIsNotCopiedIntoDetails() {
        var config = source
        config.copyDetails = true
        let event = sourceEvent(notes: "Agenda: planning\n\n" + googleBlock(meetingLink.absoluteString))
        let spec = CopyFormatter.spec(for: event, source: config)
        XCTAssertTrue(spec.notes.contains("Agenda: planning"))
        XCTAssertFalse(spec.notes.contains("Please do not edit this section"))
        XCTAssertFalse(spec.notes.contains("-::~"))
    }

    // MARK: - Writing the link so Google keeps it

    func testMeetLinkIsWrittenWithTheHostGoogleDoesNotSwap() {
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        XCTAssertTrue(spec.notes.hasPrefix("Join: https://Meet.Google.com/abc-defg-hij\n\n"))
        XCTAssertFalse(spec.notes.contains("meet.google.com"))
        // The event's URL keeps the meeting's own link: Google doesn't take it for a Meet.
        XCTAssertEqual(spec.url, meetingLink)
    }

    func testOtherLinksAreWrittenAsTheyAre() {
        let zoom = URL(string: "https://zoom.us/j/1?pwd=Ab")!
        let teams = URL(string: "https://teams.microsoft.com/meet/123?p=Xy")!
        XCTAssertEqual(CopyFormatter.joinLine(for: zoom), "Join: https://zoom.us/j/1?pwd=Ab")
        XCTAssertEqual(CopyFormatter.joinLine(for: teams), "Join: https://teams.microsoft.com/meet/123?p=Xy")
        XCTAssertEqual(CopyFormatter.joinLine(for: URL(string: "https://meet.google.com/abc-defg-hij?authuser=1")!),
                       "Join: https://Meet.Google.com/abc-defg-hij?authuser=1")
    }

    func testJoinLinkReadsTheMeetingsOwnLinkBack() {
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        XCTAssertEqual(CopyFormatter.joinLink(in: spec.notes), meetingLink)
        XCTAssertEqual(CopyFormatter.joinLink(in: spec.notes + "\n\n" + googleBlock(googlesOwnLink)), meetingLink)
        XCTAssertEqual(MeetingLink.find(url: nil, location: nil, notes: spec.notes), meetingLink)
        XCTAssertEqual(MeetingLink.find(url: URL(string: "https://Meet.Google.com/abc-defg-hij"), location: nil, notes: nil),
                       meetingLink)
    }

    /// A copy written the way versions up to 2.1.18 did, in a Google calendar that gave it a
    /// Meet of its own.
    func oldCopy(googleAddedItsMeet: Bool = true, link: String = "https://meet.google.com/abc-defg-hij") -> ExistingCopy {
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        var notes = "Join: \(link)\n\nCopied by Calendar Hub. Changes here are overwritten.\n\n" + spec.marker!.encoded
        if googleAddedItsMeet { notes += "\n\n" + googleBlock(googlesOwnLink) }
        return ExistingCopy(eventID: "old", marker: spec.marker, title: spec.title, start: spec.start, end: spec.end,
                            isAllDay: false, url: CopyFormatter.joinLink(in: notes), notes: notes, location: nil)
    }

    func plan(existing: [ExistingCopy]) -> SyncPlan {
        SyncPlanner.plan(sources: [(source, .success([sourceEvent()]))], existing: existing,
                         options: SyncOptions(daysAhead: 30))
    }

    func testCopyGoogleGaveAMeetIsMadeAgain() {
        let copy = oldCopy()
        XCTAssertTrue(CopyFormatter.hasGooglesOwnMeet(copy.notes))
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        XCTAssertEqual(plan(existing: [copy]).actions,
                       [.delete(eventID: "old", title: copy.title, start: copy.start), .create(spec)])
    }

    func testCopyIsMadeAgainOnlyOnce() {
        // Should Google still give the new copy a Meet, it stays: the copy isn't made again.
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        let notes = spec.notes + "\n\n" + googleBlock(googlesOwnLink)
        XCTAssertFalse(CopyFormatter.hasGooglesOwnMeet(notes))
        let copy = ExistingCopy(eventID: "new", marker: spec.marker, title: spec.title, start: spec.start, end: spec.end,
                                isAllDay: false, url: CopyFormatter.joinLink(in: notes), notes: notes, location: nil)
        let plan = plan(existing: [copy])
        XCTAssertTrue(plan.actions.isEmpty)
        XCTAssertEqual(plan.unchangedCount, 1)
    }

    func testNewCopyWithLowercasedHostAndGooglesBlockIsNotMadeAgain() {
        // Google (or Calendar.app) may hand the new copy back with the host in lowercase and
        // its own block added. The copy was written by this version, so it must stay: it
        // isn't deleted and made again on every sync.
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        let notes = spec.notes.replacingOccurrences(of: "Meet.Google.com", with: "meet.google.com")
            + "\n\n" + googleBlock(googlesOwnLink)
        XCTAssertFalse(CopyFormatter.hasGooglesOwnMeet(notes))
        let copy = ExistingCopy(eventID: "new", marker: spec.marker, title: spec.title, start: spec.start, end: spec.end,
                                isAllDay: false, url: CopyFormatter.joinLink(in: notes), notes: notes, location: nil)
        let plan = plan(existing: [copy])
        XCTAssertTrue(plan.actions.isEmpty)
        XCTAssertEqual(plan.unchangedCount, 1)
    }

    func testOldCopyWithoutGooglesMeetIsRewritten() {
        // In a calendar that isn't Google's: the link is just written the new way.
        let copy = oldCopy(googleAddedItsMeet: false)
        XCTAssertFalse(CopyFormatter.hasGooglesOwnMeet(copy.notes))
        let spec = CopyFormatter.spec(for: sourceEvent(), source: source)
        XCTAssertEqual(plan(existing: [copy]).actions, [.update(eventID: "old", spec)])
    }

    func testCopyOfAnotherServiceWithGooglesBlockIsNotMadeAgain() {
        XCTAssertFalse(CopyFormatter.hasGooglesOwnMeet(oldCopy(link: "https://teams.microsoft.com/meet/123").notes))
        XCTAssertFalse(CopyFormatter.hasGooglesOwnMeet("Copied by Calendar Hub.\n\n" + googleBlock(googlesOwnLink)))
    }

    func testUnclosedBlockIsDroppedToTheEnd() {
        XCTAssertEqual(CopyFormatter.withoutGoogleConferenceBlock("Agenda\n\(delimiter)\nJoin with Google Meet: x"), "Agenda\n")
        XCTAssertEqual(CopyFormatter.withoutGoogleConferenceBlock("No block here"), "No block here")
    }
}
