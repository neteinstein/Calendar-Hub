import AppKit
import CalendarHubCore
import Foundation
import WebKit

/// Reads an Outlook / Microsoft 365 calendar through a built-in browser window,
/// for accounts that can't be added to Calendar.app.
///
/// The user signs in once in the window (MFA included). Each sync reloads the Outlook
/// calendar week view in the background and records the JSON that Outlook's own web app
/// downloads. The week view leaves out meeting bodies (and so the join links), so the
/// meetings are then loaded in full through Outlook's own service, signed in the same way
/// Outlook's own requests are. `OutlookWebParser` turns all of that into events. Nothing is
/// sent anywhere else.
///
/// To Outlook this is a Safari session: the web view runs the WebKit of the Safari installed
/// on this Mac and reports its user agent, with its own cookie store, so it is one more
/// browser signed in to the account. WebKit doesn't let the web view use a security key
/// itself, so Microsoft's sign-in pages get one from `SecurityKeySignIn` (see `webAuthnScript`).
///
/// EXPERIMENTAL: this depends on how Outlook on the web loads its data, which Microsoft can
/// change at any time. If a sync can't find calendar data, the copies are left untouched.
@MainActor
final class OutlookWebSource: NSObject, ObservableObject {
    /// Change if the account uses a different Outlook host (e.g. outlook.office365.com).
    static let host = "https://outlook.office.com"

    @Published private(set) var needsSignIn = false
    /// Called when the Outlook window closes, by the user or after signing in, so the
    /// calendar is read then instead of at its next interval.
    var onWindowClosed: (() -> Void)?

    let sourceID: UUID
    private let webView: WKWebView
    private var window: NSWindow?
    /// Whether the window went to Microsoft's sign-in since it was shown. Once it comes back
    /// to Outlook, the user is signed in and the window closes itself.
    private var signingIn = false
    /// Closed by `closeWindow`, whose caller syncs, so `onWindowClosed` isn't called.
    private var closingQuietly = false
    private var urlObservation: NSKeyValueObservation?
    private var loadingObservation: NSKeyValueObservation?
    /// Waiting to see that a finished Outlook page stays put before closing the window.
    private var closeAfterSignIn: Task<Void, Never>?
    private var captured: [Data] = []
    /// On a clock that setting the time doesn't move, like the waits that use it.
    private var lastCaptureAt: ContinuousClock.Instant?
    private var isFetching = false
    /// Writing two way sync's Busy events, which needs the page as the last fetch left it.
    private var isWriting = false
    /// The Busy events in the calendar, as the last fetch found them. Nil when it couldn't
    /// tell, with the reason in `busyProblem`.
    private(set) var busyEvents: [ExistingCopy]?
    private(set) var busyProblem: String?
    /// Outlook answered 440 ("Login Time-out") since the read started: the sign-in has run
    /// out though the page is still Outlook's. Set by the page scripts, see `captureScript`.
    private var sawLoginTimeout = false
    private var signedOutReason: String?
    /// When this read first found the page on Microsoft's sign-in, for `staysOnSignIn`.
    private var signInSince: ContinuousClock.Instant?
    /// Whether this read picked the account on Microsoft's "Pick an account", which it does
    /// once at most: a page that comes back to it after that needs the user.
    private var pickedAccount = false
    /// How long a read lets Microsoft's sign-in take to send the page back to Outlook by itself.
    private static let signInGrace: Duration = .seconds(20)
    /// Which of `OutlookWebCalendarView.requests` Outlook last answered, tried first next time.
    private var calendarViewRequest: Int?
    private let securityKey = SecurityKeySignIn()

    init(sourceID: UUID) {
        self.sourceID = sourceID

        let config = WKWebViewConfiguration()
        // One persistent cookie store per source, so several Outlook accounts can each stay
        // signed in.
        config.websiteDataStore = WKWebsiteDataStore(forIdentifier: sourceID)
        config.userContentController.addUserScript(
            WKUserScript(source: Self.captureScript, injectionTime: .atDocumentStart, forMainFrameOnly: false))
        config.userContentController.addUserScript(
            WKUserScript(source: Self.bridgeScript, injectionTime: .atDocumentStart, forMainFrameOnly: false,
                         in: Self.bridgeWorld))
        config.userContentController.addUserScript(
            WKUserScript(source: Self.webAuthnScript, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        config.userContentController.addUserScript(
            WKUserScript(source: Self.hideWebAuthnScript, injectionTime: .atDocumentStart, forMainFrameOnly: false))

        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 1200, height: 860), configuration: config)
        webView.customUserAgent = Self.safariUserAgent()
        super.init()
        webView.configuration.userContentController.add(
            WeakMessageHandler(self), contentWorld: Self.bridgeWorld, name: "calsync")
        webView.configuration.userContentController.addScriptMessageHandler(
            WeakReplyHandler(self), contentWorld: .page, name: "calsyncSecurityKey")
        urlObservation = webView.observe(\.url) { [weak self] webView, _ in
            MainActor.assumeIsolated { self?.urlChanged(webView.url) }
        }
        loadingObservation = webView.observe(\.isLoading) { [weak self] webView, _ in
            MainActor.assumeIsolated { self?.urlChanged(webView.url) }
        }
    }

    /// The user agent of the Safari installed on this Mac, whose WebKit is the one the web view
    /// runs. WKWebView's own user agent names no browser, and Outlook turns away browsers it
    /// doesn't recognise and nags about versions it no longer supports. The macOS version is
    /// the one Safari itself has reported since 10.15, and the WebKit build is fixed the same way.
    static func safariUserAgent() -> String {
        let version = Bundle(path: "/Applications/Safari.app")?
            .object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) "
            + "Version/\(version ?? "26.0") Safari/605.1.15"
    }

    /// Where the app's own scripts run: the same pages, with their own JavaScript globals. The
    /// page can't see what they define there, the `calsync` message handler included, nor
    /// change the functions they call. Only `captureScript` runs in the page's world, as it has
    /// to in order to see the page's requests.
    private static var bridgeWorld: WKContentWorld { .world(name: "CalendarHub") }

    /// Releases the web view so its stored sign-in can be deleted.
    func tearDown() {
        securityKey.cancel()
        onWindowClosed = nil
        urlObservation = nil
        loadingObservation = nil
        closeAfterSignIn?.cancel()
        window?.close()
        window = nil
        webView.stopLoading()
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
    }

    // MARK: - Sign-in window

    /// Shows Outlook in a normal window so the user can sign in or check what's loaded.
    func showWindow(title: String) {
        let window = self.window ?? makeWindow()
        window.title = "Outlook – \(title)"
        signingIn = isSignInPage(webView.url)
        if webView.url == nil {
            webView.load(URLRequest(url: Self.weekURL(for: Date())))
        }
        if !window.isVisible { window.center() }
        window.bringToFront()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 860),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = webView
        window.delegate = self
        self.window = window
        return window
    }

    /// Closes the window, if open, without `onWindowClosed`: for a caller about to sync anyway.
    func closeWindow() {
        guard let window, window.isVisible else { return }
        closingQuietly = true
        window.close()
        closingQuietly = false
    }

    /// Closes the window once a sign-in in it is done: Microsoft sends it back to Outlook. Left
    /// open, it would keep every sync from reading this calendar, and it is easily lost behind
    /// other windows.
    ///
    /// Only once an Outlook page has finished loading, and is still there a moment later. The
    /// URL changes as soon as a navigation starts, and Microsoft hands the sign-in to Outlook
    /// with a form POST: closing then, and syncing (which loads another page), cancelled that
    /// POST before Outlook could keep the sign-in, and the next try showed the account picker
    /// again. Outlook may also bounce back to Microsoft's sign-in before it settles.
    private func urlChanged(_ url: URL?) {
        guard window?.isVisible == true, let url else { return }
        if Self.isSignInHost(url) {
            signingIn = true
            closeAfterSignIn?.cancel()
            closeAfterSignIn = nil
        } else if signingIn, Self.isOutlookHost(url), !webView.isLoading, closeAfterSignIn == nil {
            closeAfterSignIn = Task { [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard let self, !Task.isCancelled else { return }
                self.closeAfterSignIn = nil
                guard self.signingIn, self.window?.isVisible == true, !self.webView.isLoading,
                      let url = self.webView.url, Self.isOutlookHost(url) else { return }
                self.signingIn = false
                AppLog.write("Calendar Hub: signed in to Outlook, closing its window")
                self.window?.close()
            }
        }
    }

    // MARK: - Fetching

    func fetch(from start: Date, to end: Date) async -> SourceFetchResult {
        guard !isFetching, !isWriting else { return .failure("Already reading Outlook") }
        busyEvents = nil
        busyProblem = "Outlook wasn't read."
        // Loading would navigate away from whatever the user is doing in the window
        // (e.g. signing in), so wait until it's closed.
        if window?.isVisible == true {
            return .failure("Outlook window is open. Close it after signing in to sync.")
        }
        isFetching = true
        defer { isFetching = false }
        let result = await read(from: start, to: end)
        await clearCaches()
        return result
    }

    /// Takes the web view's HTTP caches off the disk: what Outlook downloaded on this read,
    /// the meetings included, would otherwise stay in the app's WebKit folder in the user's
    /// Library, which any app running as the user can read. The sign-in (cookies and site
    /// data) stays, so the next read needs no signing in.
    private func clearCaches() async {
        let types: Set<String> = [
            WKWebsiteDataTypeDiskCache, WKWebsiteDataTypeMemoryCache, WKWebsiteDataTypeOfflineWebApplicationCache,
            WKWebsiteDataTypeFetchCache,
        ]
        await webView.configuration.websiteDataStore.removeData(ofTypes: types, modifiedSince: .distantPast)
    }

    private func read(from start: Date, to end: Date) async -> SourceFetchResult {
        captured = []
        sawLoginTimeout = false
        signedOutReason = nil
        signInSince = nil
        pickedAccount = false
        var onScreen: [SourceEvent] = []
        var calendarViewFailed = false
        var calendar = Calendar.current
        calendar.firstWeekday = 2 // Monday
        // The week view only loads one week, so read every week the sync window touches.
        // Outlook ignores the date in the URL and opens the current week, so load that and
        // move on with Outlook's own "next week" button.
        for (index, weekStart) in Self.weekStarts(from: start, to: end).enumerated() {
            var before = captured.count
            lastCaptureAt = nil
            if index == 0 {
                webView.load(URLRequest(url: Self.weekURL(for: weekStart)))
                // Outlook opens the view last used on the account, not the one in the URL. In
                // Day or Month view there's no "next week" button, so switch to Week first.
                switch await ensureWeekView() {
                case .alreadyWeek: break
                case .switched:
                    // What arrived before the switch covers only the old view (e.g. one day).
                    before = captured.count
                    lastCaptureAt = nil
                case .failed:
                    if await isSignedOut() { break } // reported below
                    return .failure("Couldn't switch Outlook to its week view.")
                }
            } else {
                // The first week's data arrives before Outlook has finished starting up; a
                // click that early can move the page without its data ever being requested.
                if index == 1 { try? await Task.sleep(nanoseconds: 5_000_000_000) }
                if await !clickNextWeek() {
                    return .failure("Couldn't move to the next week in Outlook.")
                }
            }
            // Check against the whole week: Outlook loads all of it, including days already
            // past (on a weekend the work week view shows the week just ended).
            let week = calendar.dateInterval(of: .weekOfYear, for: weekStart)
            let weekFrom = week?.start ?? weekStart, weekTo = week?.end ?? end
            var loaded = await waitForCalendarData(after: before, from: weekFrom, to: weekTo)

            if await isSignedOut() { return signedOut() }
            // Outlook can load the next week ahead of time, with the week before it, and then
            // ask for nothing when it's shown.
            if !loaded {
                loaded = OutlookWebParser.events(fromPayloads: captured)
                    .contains { $0.start >= weekFrom && $0.start < weekTo }
            }
            // Outlook doesn't always fetch a week in a way we can capture (it can come from a
            // background worker). Ask its service for the week then, the way it asks for a
            // meeting in full: the meetings on the page have no item ids, and without them two
            // way sync can't tell its Busy events apart.
            if !loaded, !calendarViewFailed {
                if let answer = await loadWeek(from: weekFrom, to: weekTo) {
                    captured.append(answer)
                    loaded = true
                } else {
                    // Each try can take a while; one that fails for one week fails for the rest.
                    calendarViewFailed = true
                }
            }
            // The meetings Outlook shows on the page are always there.
            if !loaded {
                let shown = await meetingsOnScreen(from: weekFrom, to: weekTo)
                onScreen += shown
                loaded = !shown.isEmpty
            }
            // No meeting in the week almost always means its data didn't load (Outlook can
            // answer with another week). Fail, so existing copies are left alone.
            if !loaded {
                let weekName = weekFrom.formatted(.dateTime.day().month())
                // The page's host only: its path and query are the account's own business.
                AppLog.write("Calendar Hub: Outlook week of \(weekName) not read: \(captured.count - before) responses, page on \(webView.url?.host ?? "none")")
                return .failure("Couldn't read the Outlook calendar for the week of \(weekName) (no calendar data loaded).")
            }
        }

        let itemIDs = OutlookWebParser.itemIDs(fromPayloads: captured)
        let details = await loadDetails(itemIDs: itemIDs)
        // Outlook can show what it had loaded before its sign-in ran out, and say so only
        // afterwards, or answer only the meetings asked for in full with a 440.
        if await isSignedOut() { return signedOut() }
        needsSignIn = false
        // Captured data first: it has more detail (meeting links, declined, all day).
        var seen: Set<String> = []
        let events = (OutlookWebParser.events(fromPayloads: captured, details: details) + onScreen)
            .map { event -> SourceEvent in
                var event = event
                event.title = event.title.trimmingCharacters(in: .whitespaces)
                event.key = OutlookWebParser.screenKey(title: event.title, start: event.start)
                return event
            }
            .filter { seen.insert($0.key).inserted }
            .filter { $0.end > start && $0.start < end }
        readBusyEvents(itemIDs: itemIDs, details: details, readFromScreen: !onScreen.isEmpty, from: start, to: end)
        let withLinks = events.filter { $0.meetingURL != nil }.count
        AppLog.write("Calendar Hub: Outlook \(events.count) meetings, \(details.count) detail responses, \(withLinks) with a meeting link")
        return .success(events)
    }

    private func signedOut() -> SourceFetchResult {
        needsSignIn = true
        AppLog.write("Calendar Hub: signed out of Outlook (\(signedOutReason ?? "sign-in page"))")
        return .failure("Signed out of Outlook. Open the Outlook window to sign in again.")
    }

    /// Whether Outlook's sign-in has run out: the page went to Microsoft's sign-in and stayed
    /// there, or it stayed on Outlook, which then answers 440 or puts up a notice asking to sign
    /// in again (a bar across the top of the page) while still showing what it had loaded. The
    /// reason goes to `signedOutReason`, for the log.
    private func isSignedOut() async -> Bool {
        if let page = await staysOnSignIn() {
            signedOutReason = page
            return true
        }
        if sawLoginTimeout {
            signedOutReason = "Outlook answered 440"
            return true
        }
        let notices = (try? await webView.evaluateJavaScript(Self.noticesScript, contentWorld: Self.bridgeWorld) as? [String]) ?? []
        guard notices.contains(where: OutlookWebParser.isSignedOutNotice) else { return false }
        signedOutReason = "Outlook asks to sign in again"
        return true
    }

    /// Whether the page went to Microsoft's sign-in and stays off Outlook. Outlook's own sign-in
    /// runs out after about an hour; Outlook then sends the page to Microsoft's sign-in, which
    /// sends it straight back, signed in again, when it can do that without the user (a browser
    /// shows a flash of it). So the page has until `signInGrace` after it first went there in
    /// this read to come back. Off Outlook until then (on Microsoft's sign-in, or on the
    /// organization's own sign-in it moved on to), the user has to sign in: answers where the
    /// page stopped, for the log, or nil when it is back on Outlook.
    ///
    /// Microsoft can also stop on "Pick an account", offering just the account signed in to this
    /// window, which one click on it signs in again. The read clicks it, once, when the user
    /// isn't using the window (see `MicrosoftSignInPage`), and gives the page `signInGrace` again
    /// from there.
    private func staysOnSignIn() async -> String? {
        let onOutlook = { [webView] in webView.url.map(Self.isOutlookHost) ?? false }
        guard isSignInPage(webView.url) || (signInSince != nil && !onOutlook()) else { return nil }
        var since = signInSince ?? .now
        signInSince = since
        while !onOutlook() {
            // The user opened the window to sign in: the read mustn't load pages under them.
            if window?.isVisible == true { return "sign-in page, Outlook window open" }
            if ContinuousClock.now - since >= Self.signInGrace { return await signInPageDescription() }
            // A moment on the page first: Microsoft may still be on its way back to Outlook.
            if !pickedAccount, ContinuousClock.now - since >= .seconds(2), await pickTheOneAccount() {
                pickedAccount = true
                since = .now
                signInSince = since
            }
            try? await Task.sleep(for: .milliseconds(500))
        }
        // A 440 from before was the sign-in that just got renewed.
        sawLoginTimeout = false
        AppLog.write("Calendar Hub: Outlook went through Microsoft's sign-in and back")
        return nil
    }

    /// What Microsoft's sign-in page shows now, or nil when the page isn't on it.
    private func signInPage() async -> MicrosoftSignInPage? {
        guard isSignInPage(webView.url) else { return nil }
        let facts = try? await webView.evaluateJavaScript(MicrosoftSignInPage.factsScript, contentWorld: Self.bridgeWorld)
        return MicrosoftSignInPage(facts: facts)
    }

    /// Picks the account on Microsoft's "Pick an account" when it offers only the one, as the user
    /// would. Answers whether it did.
    private func pickTheOneAccount() async -> Bool {
        guard let page = await signInPage(), page.picksAccountItself else { return false }
        let picked = (try? await webView.evaluateJavaScript(MicrosoftSignInPage.pickScript, contentWorld: Self.bridgeWorld) as? Bool) ?? false
        if picked { AppLog.write("Calendar Hub: Microsoft's sign-in asked which account to use for Outlook; picked the only one") }
        return picked
    }

    /// Where the page stopped instead of coming back to Outlook, for the log. Microsoft's own
    /// host and what its page asks; not the organization's own sign-in host, nor any path.
    private func signInPageDescription() async -> String {
        guard let url = webView.url, Self.isSignInHost(url) else { return "the organization's own sign-in page" }
        let page = await signInPage()
        return "sign-in page on \(url.host ?? "Microsoft"), which \(page?.summary ?? "was still loading")"
            + (pickedAccount ? ", after picking the account" : "")
    }

    /// The text of what Outlook shows as notices: bars, alerts, dialogs. Short ones only, so a
    /// whole page that happens to be marked up as one isn't read.
    static let noticesScript = """
    (() => {
      const selector = '[role=alert], [role=alertdialog], [role=status], [role=dialog], [aria-live], '
        + '[class*="MessageBar"], [class*="messageBar"]';
      const texts = [];
      for (const e of document.querySelectorAll(selector)) {
        const text = (e.innerText || e.textContent || '').trim();
        if (text && text.length <= 500) texts.push(text);
      }
      return texts;
    })()
    """

    /// Finds the Busy events two way sync wrote, for `applyBusy`. Only from a read that got
    /// every week's data and every meeting in full: a Busy event missed here would get another
    /// added next to it on every sync.
    private func readBusyEvents(itemIDs: [String], details: [Data], readFromScreen: Bool, from start: Date, to end: Date) {
        if readFromScreen {
            busyProblem = "Outlook's calendar data couldn't be read in full, so Busy events weren't changed."
        } else if !itemIDs.isEmpty && details.isEmpty {
            busyProblem = "Outlook didn't let the app load meetings in full, so Busy events weren't changed."
        } else if let found = OutlookWebParser.busyEvents(fromPayloads: captured, details: details, sourceID: sourceID) {
            busyEvents = found.filter { $0.end > start && $0.start < end }
            busyProblem = nil
        } else {
            busyProblem = "Some events titled like Busy events couldn't be loaded in full, so Busy events weren't changed."
        }
    }

    // MARK: - Writing (two way sync)

    /// Makes the Busy-event changes in `plan` through Outlook's own service, signed in the way
    /// Outlook's own requests are. Needs the page the last fetch loaded, so call it right after
    /// a fetch that found `busyEvents`. Returns a message per change that failed.
    ///
    /// EXPERIMENTAL, like reading: this depends on how Outlook on the web saves events.
    func applyBusy(_ plan: SyncPlan) async -> [String] {
        guard !plan.isEmpty else { return [] }
        guard !isFetching, !isWriting else { return ["Already reading Outlook."] }
        if window?.isVisible == true {
            return ["Outlook window is open. Close it to update Busy events."]
        }
        guard busyEvents != nil, !isSignInPage(webView.url) else {
            return [busyProblem ?? "Outlook wasn't read, so Busy events weren't changed."]
        }
        isWriting = true
        defer { isWriting = false }

        var errors: [String] = []
        for action in plan.actions {
            for request in OutlookWebWriter.requests(for: action) {
                let answer = await call(request)
                if let problem = OutlookWebWriter.problem(inResponse: answer) {
                    errors.append("\(action.title), \(action.start.formatted(date: .abbreviated, time: .shortened)): \(problem)")
                    break
                }
            }
        }
        // The Busy events are read again on the next fetch.
        busyEvents = nil
        busyProblem = "Outlook wasn't read since its Busy events changed."
        AppLog.write("Calendar Hub: Outlook Busy events, \(plan.actions.count) changes, \(errors.count) failed")
        return errors
    }

    private func call(_ request: OutlookWebWriter.Request) async -> String? {
        await withCheckedContinuation { continuation in
            webView.callAsyncJavaScript(
                Self.callScript, arguments: ["action": request.action, "request": request.body],
                in: nil, in: Self.bridgeWorld
            ) { result in
                continuation.resume(returning: (try? result.get()) as? String)
            }
        }
    }

    /// Loads the meetings in full (body, join link). Returns the raw responses, or nothing if
    /// Outlook didn't make a service call the page could copy its sign-in from; the meetings
    /// are then copied without those details.
    private func loadDetails(itemIDs: [String]) async -> [Data] {
        guard !itemIDs.isEmpty else { return [] }
        return await withCheckedContinuation { continuation in
            webView.callAsyncJavaScript(Self.detailsScript, arguments: ["ids": itemIDs], in: nil, in: Self.bridgeWorld) { result in
                let texts = (try? result.get()) as? [String] ?? []
                continuation.resume(returning: texts.map { Data($0.utf8) })
            }
        }
    }

    /// Asks Outlook's service for the meetings starting in `[from, to)`, trying each way of
    /// asking in `OutlookWebCalendarView` (the one that last worked first) until one answers
    /// with them. Returns that answer, or nil when none did.
    private func loadWeek(from: Date, to: Date) async -> Data? {
        let requests = OutlookWebCalendarView.requests(from: from, to: to)
        var order = Array(requests.indices)
        if let known = calendarViewRequest, order.contains(known) {
            order.removeAll { $0 == known }
            order.insert(known, at: 0)
        }
        let weekName = from.formatted(.dateTime.day().month())
        for index in order {
            guard let text = await call(requests[index]) else { continue }
            let answer = Data(text.utf8)
            if OutlookWebCalendarView.answers(answer, from: from, to: to) {
                calendarViewRequest = index
                AppLog.write("Calendar Hub: Outlook week of \(weekName) loaded through \(requests[index].action) (\(index + 1))")
                return answer
            }
        }
        AppLog.write("Calendar Hub: Outlook week of \(weekName) not captured and not loaded through its service; reading the page")
        return nil
    }

    /// Reads the meetings Outlook shows for `[from, to)` from the page, waiting up to 10 s
    /// for them to render.
    private func meetingsOnScreen(from: Date, to: Date) async -> [SourceEvent] {
        let script = "[...document.querySelectorAll('[aria-label]')].map(e => e.getAttribute('aria-label'))"
        for _ in 0..<10 {
            let labels = (try? await webView.evaluateJavaScript(script, contentWorld: Self.bridgeWorld) as? [String]) ?? []
            let events = OutlookWebParser.events(fromScreenLabels: labels)
                .filter { $0.start >= from && $0.start < to }
            if !events.isEmpty { return events }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return []
    }

    /// Waits until Outlook has downloaded a meeting starting in `[from, to)` and gone quiet
    /// for 3 s, up to 15 s. Returns whether that data arrived.
    private func waitForCalendarData(after before: Int, from: Date, to: Date) async -> Bool {
        // Not wall-clock time: the clock set back during a read would keep it waiting for hours.
        var deadline = ContinuousClock.now + .seconds(15)
        var checked = before
        var loaded = false
        while ContinuousClock.now < deadline {
            try? await Task.sleep(nanoseconds: 500_000_000)
            let checking = ContinuousClock.now, onSignIn = isSignInPage(webView.url)
            if await isSignedOut() { return false }
            // The time the page took going through Microsoft's sign-in and back doesn't count.
            if onSignIn { deadline += ContinuousClock.now - checking }
            if !loaded, captured.count > checked {
                loaded = OutlookWebParser.events(fromPayloads: Array(captured[checked...]))
                    .contains { $0.start >= from && $0.start < to }
                checked = captured.count
            }
            if loaded, let last = lastCaptureAt, ContinuousClock.now - last > .seconds(3) { return true }
        }
        return loaded
    }

    /// Clicks Outlook's "next week" button, waiting up to 5 s for it to render. Clicked once
    /// only: each click moves another week.
    private func clickNextWeek() async -> Bool {
        let script = """
        (() => {
          \(Self.labelMatchers)
          const button = [...document.querySelectorAll('button[aria-label]')]
            // The label can carry the target dates: "Go to next week October 26–30, 2026".
            .find(b => isNextWeek(b.getAttribute('aria-label')));
          if (!button) return false;
          button.click();
          return true;
        })()
        """
        for _ in 0..<5 {
            if (try? await webView.evaluateJavaScript(script, contentWorld: Self.bridgeWorld) as? Bool) == true { return true }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return false
    }

    /// Recognizes Outlook's buttons by their labels, in English, Portuguese, French, German,
    /// Spanish and Italian: "Go to next week", "Ir para a próxima semana", "Aller à la semaine
    /// suivante", "Zur nächsten Woche wechseln", "Ir a la semana siguiente", "Vai alla
    /// settimana successiva"; "Go to today" ("Hoje", "Aujourd'hui", "Heute", "Hoy", "Oggi");
    /// and the "Week" view ("Semana", "Semaine", "Woche", "Settimana"). Matched on the label
    /// lowercased and without accents. A meeting's label has its times, so one titled "Next
    /// week planning" isn't taken for the button.
    static let labelMatchers = #"""
    const fold = l => (l || '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();
    const hasTime = l => /\d{1,2}:\d{2}/.test(l);
    const NEXT = /\b(next|proxim|seguinte|suivant|prochain|nachst|siguiente|successiv|prossim)/;
    const WEEK = /(week|\bsemana|\bsemaine|woche|\bsettimana)/;
    const TODAY = /\b(today|hoje|aujourd|heute|hoy|oggi)\b/;
    const isNextWeek = l => { l = fold(l); return NEXT.test(l) && WEEK.test(l) && !hasTime(l); };
    const isToday = l => { l = fold(l); return TODAY.test(l) && !hasTime(l); };
    const isWeekView = l => ['week', 'semana', 'semaine', 'woche', 'settimana'].includes(fold(l));
    """#

    private enum WeekViewResult { case alreadyWeek, switched, failed }

    /// Makes sure Outlook shows a week (Week or Work week view), clicking its "Week" view
    /// button when it opened in another view (Day, Month, ...). Decided from the page, not
    /// the URL: right after loading, the URL is still the one requested. Clicking also changes
    /// the view Outlook remembers for the account. Waits up to 30 s in all.
    private func ensureWeekView() async -> WeekViewResult {
        let script = """
        (() => {
          \(Self.labelMatchers)
          const labels = [...document.querySelectorAll('button[aria-label]')]
            .map(b => [b, b.getAttribute('aria-label')]);
          if (labels.some(([, l]) => isNextWeek(l))) return 'week';
          // "Go to today" is there once the calendar has loaded, in every view.
          if (!labels.some(([, l]) => isToday(l))) return 'loading';
          const week = labels.find(([, l]) => isWeekView(l));
          if (!week) return 'no-week-button';
          week[0].click();
          return 'clicked';
        })()
        """
        var clicked = false
        for _ in 0..<30 {
            if await isSignedOut() { return .failed }
            switch (try? await webView.evaluateJavaScript(script, contentWorld: Self.bridgeWorld) as? String) ?? "loading" {
            case "week": return clicked ? .switched : .alreadyWeek
            case "clicked": clicked = true
            case "no-week-button": return .failed
            default: break
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        return .failed
    }

    private func isSignInPage(_ url: URL?) -> Bool {
        url.map(Self.isSignInHost) ?? false
    }

    /// Microsoft's sign-in hosts: work and personal accounts, and the security key page.
    static let signInHosts = ["login.microsoftonline.com", "login.microsoft.com", "login.live.com"]

    /// Where Microsoft sends a signed-in account: the host loaded, or the one Outlook moves it to.
    static let outlookHosts = ["outlook.office.com", "outlook.office365.com", "outlook.cloud.microsoft", "outlook.live.com"]

    static func isOutlookHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return outlookHosts.contains(host)
    }

    static func isSignInHost(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return signInHosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    fileprivate func receive(_ message: WKScriptMessage) {
        if let body = message.body as? [String: Any], body["loginTimeout"] as? Bool == true {
            sawLoginTimeout = true
            return
        }
        // Only a running fetch reads the captured data, and it starts from none. Between
        // fetches Outlook goes on loading data in the background (and mail, if the user reads
        // it in the window), which would otherwise pile up here for as long as the app runs.
        guard isFetching, let text = message.body as? String else { return }
        captured.append(Data(text.utf8))
        lastCaptureAt = .now
    }

    fileprivate func receiveSecurityKey(_ message: WKScriptMessage, reply: @escaping (Any?, String?) -> Void) {
        Task { reply(await securityKey.handle(message, window: window), nil) }
    }

    // MARK: - URLs

    static func weekURL(for date: Date) -> URL {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return URL(string: "\(host)/calendar/view/week/\(c.year!)/\(c.month!)/\(c.day!)")!
    }

    static func weekStarts(from start: Date, to end: Date) -> [Date] {
        var calendar = Calendar.current
        calendar.firstWeekday = 2 // Monday
        var weeks: [Date] = []
        var cursor = calendar.dateInterval(of: .weekOfYear, for: start)?.start ?? start
        while cursor < end {
            weeks.append(max(cursor, start))
            cursor = calendar.date(byAdding: .weekOfYear, value: 1, to: cursor)!
        }
        return weeks
    }

    /// Wraps `fetch` and `XMLHttpRequest` in the page and hands responses from calendar
    /// endpoints, and the URL and headers of Outlook's own service calls (which carry its
    /// sign-in), to `bridgeScript`. Read-only: requests are passed through unchanged.
    ///
    /// This is the one script in the page's own world, and it leaves nothing there for the page
    /// to find. The wrappers are proxies of the functions they wrap, so they keep their names
    /// and lengths, and `toString` gives the native source for them (and for itself). What they
    /// see goes through a detached element only the two scripts hold (see `bridgeScript`),
    /// using DOM functions taken before any of the page's scripts ran.
    static let captureScript = #"""
    (function () {
      // graphql carries the weeks after the first one. SaveCalendarView only stores which
      // view is shown and has no events.
      const RX = /^(?!.*savecalendarview).*(calendarview|finditem|calendaritem|startupdata|\/events|graphql)/i;
      const MAX = 8 * 1024 * 1024;
      const apply = Reflect.apply, stringify = JSON.stringify, NativeEvent = Event;
      const call = Function.prototype.call;
      const setAttribute = call.bind(Element.prototype.setAttribute);
      const removeAttribute = call.bind(Element.prototype.removeAttribute);
      const dispatch = call.bind(EventTarget.prototype.dispatchEvent);
      const native = call.bind(WeakMap.prototype.get);

      // The bridge's end: offered while both scripts start, before the page has any listener.
      let port = null;
      function take(event) {
        if (port || !event.relatedTarget) return;
        port = event.relatedTarget;
        port.setAttribute('connected', '');
        document.removeEventListener('calsync-port', take);
      }
      document.addEventListener('calsync-port', take);
      document.dispatchEvent(new Event('calsync-hello'));

      function post(type, text) {
        if (!port) return;
        setAttribute(port, 'data', text);
        dispatch(port, new NativeEvent(type));
        removeAttribute(port, 'data');
      }
      function send(text) {
        try {
          if (!text || text.length > MAX) return;
          const c = text.trimStart()[0];
          if (c !== '{' && c !== '[') return;
          post('calsync-response', text);
        } catch (e) {}
      }
      function remember(url, headers) {
        try {
          if (!/\/service\.svc/i.test(String(url))) return;
          post('calsync-service', stringify({ url: new URL(String(url), location.href).href, headers: headers }));
        } catch (e) {}
      }
      // 440 ("Login Time-out") from Outlook itself: its sign-in has run out.
      function checkStatus(url, status) {
        try {
          if (status === 440 && new URL(String(url), location.href).origin === location.origin) post('calsync-signedout', '');
        } catch (e) {}
      }
      function headersOf(source, into) {
        try { if (source) new Headers(source).forEach((v, k) => { into[k] = v; }); } catch (e) {}
        return into;
      }

      // Wrapper -> the function it wraps, whose source `toString` gives for it.
      const wrapped = new WeakMap();
      function wrap(target, trap) {
        const wrapper = new Proxy(target, { apply: trap });
        wrapped.set(wrapper, target);
        return wrapper;
      }
      Function.prototype.toString = wrap(Function.prototype.toString,
        (toString, self, args) => apply(toString, native(wrapped, self) || self, args));

      if (window.fetch) {
        window.fetch = wrap(window.fetch, (fetch, self, args) => {
          const p = apply(fetch, self, args);
          try {
            const input = args[0], init = args[1];
            const url = typeof input === 'string' ? input : (input && input.url) || '';
            if (RX.test(url)) p.then(r => r.clone().text()).then(send).catch(() => {});
            p.then(r => checkStatus(url, r.status)).catch(() => {});
            const headers = headersOf(input && input.headers, {});
            remember(url, headersOf(init && init.headers, headers));
          } catch (e) {}
          return p;
        });
      }

      // Per request: { url, headers }, until it is sent.
      const requests = new WeakMap();
      const proto = XMLHttpRequest.prototype;
      proto.open = wrap(proto.open, (open, self, args) => {
        try { requests.set(self, { url: String(args[1]), headers: {} }); } catch (e) {}
        return apply(open, self, args);
      });
      proto.setRequestHeader = wrap(proto.setRequestHeader, (setHeader, self, args) => {
        try {
          const request = requests.get(self);
          if (request) request.headers[String(args[0]).toLowerCase()] = String(args[1]);
        } catch (e) {}
        return apply(setHeader, self, args);
      });
      proto.send = wrap(proto.send, (xsend, self, args) => {
        try {
          const request = requests.get(self);
          if (request) {
            requests.delete(self);
            remember(request.url, request.headers);
            const url = request.url;
            self.addEventListener('loadend', function () { checkStatus(url, this.status); });
            if (RX.test(request.url)) {
              self.addEventListener('load', function () {
                try {
                  if (this.responseType === '' || this.responseType === 'text') send(this.responseText);
                  else if (this.responseType === 'json') send(stringify(this.response));
                } catch (e) {}
              });
            }
          }
        } catch (e) {}
        return apply(xsend, self, args);
      });
    })();
    """#

    /// Runs in `bridgeWorld`: forwards what `captureScript` sees to the app, and gives
    /// `detailsScript` and `callScript` `window.__calsync.loadItems` and `call`, which send
    /// requests to Outlook's service with the remembered sign-in headers. None of it is visible
    /// to the page.
    ///
    /// The two scripts talk through a detached element, which the page can't reach. It goes to
    /// `captureScript` as the `relatedTarget` of an event on the document, both scripts running
    /// before any of the page's: WebKit doesn't say which world's scripts run first, so this
    /// one offers it when it starts and again when `captureScript` says hello, until taken.
    static let bridgeScript = #"""
    (function () {
      if (window.__calsync) return;
      const handler = window.webkit.messageHandlers.calsync;
      // Outlook's last service call: { url, headers }.
      let service = null;

      const port = document.createElement('div');
      port.addEventListener('calsync-response', () => {
        try { handler.postMessage(port.getAttribute('data')); } catch (e) {}
      });
      port.addEventListener('calsync-signedout', () => {
        try { handler.postMessage({ loginTimeout: true }); } catch (e) {}
      });
      port.addEventListener('calsync-service', () => {
        try { service = JSON.parse(port.getAttribute('data')); } catch (e) {}
      });
      function offer() {
        document.dispatchEvent(new MouseEvent('calsync-port', { relatedTarget: port }));
        if (port.hasAttribute('connected')) document.removeEventListener('calsync-hello', offer);
      }
      document.addEventListener('calsync-hello', offer);
      offer();

      // Sends one request to Outlook's service, with the sign-in headers of its last service
      // call, as Outlook itself does: in the body and, if Outlook refuses that, in the
      // x-owa-urlpostdata header that newer Outlook versions use. Returns the response text, or
      // null without a service call to take the sign-in from or when Outlook refuses it.
      async function call(action, request) {
        if (!service) return null;
        const url = new URL(service.url);
        url.searchParams.set('action', action);
        url.searchParams.delete('n');
        const base = {};
        for (const [k, v] of Object.entries(service.headers)) {
          if (!/^(content-length|content-type|action|x-owa-urlpostdata|x-owa-actionname|x-owa-actionid)$/i.test(k)) base[k] = v;
        }
        base['action'] = action;
        base['content-type'] = 'application/json; charset=utf-8';
        async function post(headers, body) {
          const controller = new AbortController();
          const timer = setTimeout(() => controller.abort(), 20000);
          try {
            const r = await fetch(url.href, {
              method: 'POST', headers, body, credentials: 'include', signal: controller.signal,
            });
            if (r.status === 440) handler.postMessage({ loginTimeout: true });
            return r.ok ? await r.text() : null;
          } catch (e) {
            return null;
          } finally {
            clearTimeout(timer);
          }
        }
        const headers = withNewIDs(base);
        const text = await post(headers, request);
        if (text !== null) return text;
        return await post(Object.assign({}, headers, { 'x-owa-urlpostdata': encodeURIComponent(request) }), '');
      }

      // Asks Outlook's service for the meetings in full, as Outlook itself does when a
      // meeting is opened. Returns the response texts, or none without a service call to take
      // the sign-in from.
      async function loadItems(ids) {
        if (!service || !ids || !ids.length) return [];
        const out = [];
        const size = 10;
        for (let i = 0; i < ids.length; i += size) {
          const request = JSON.stringify({
            __type: 'GetItemJsonRequest:#Exchange',
            Header: { __type: 'JsonRequestHeaders:#Exchange', RequestServerVersion: 'Exchange2013' },
            Body: {
              __type: 'GetItemRequest:#Exchange',
              ItemShape: { __type: 'ItemResponseShape:#Exchange', BaseShape: 'AllProperties', BodyType: 'HTML' },
              ItemIds: ids.slice(i, i + size).map(id => ({ __type: 'ItemId:#Exchange', Id: id })),
            },
          });
          const text = await call('GetItem', request);
          if (text) out.push(text);
        }
        return out;
      }
      // A correlation or request id identifies one request, so each request gets its own
      // rather than the id of the call the headers were taken from.
      function withNewIDs(headers) {
        const out = Object.assign({}, headers);
        for (const k of Object.keys(out)) {
          if (/correlation|request-?id/i.test(k) && /^[0-9a-f-]{36}$/i.test(out[k])) out[k] = crypto.randomUUID();
        }
        return out;
      }

      window.__calsync = { loadItems, call };
    })();
    """#

    /// Runs in `bridgeWorld` (`callAsyncJavaScript`, with `ids`): loads the meetings in full
    /// through `bridgeScript`'s `loadItems`. Returns the response texts.
    static let detailsScript = #"""
    const api = window.__calsync;
    return api ? await api.loadItems(ids) : [];
    """#

    /// Runs in `bridgeWorld` (`callAsyncJavaScript`, with `action` and `request`): sends one
    /// request to Outlook's service through `bridgeScript`'s `call`. Returns the response text,
    /// or null.
    static let callScript = #"""
    const api = window.__calsync;
    return api ? await api.call(action, request) : null;
    """#

    /// Gives Microsoft's sign-in pages a `navigator.credentials.get` that works: WebKit's own
    /// fails at once in the web view, which isn't a browser Apple has approved. Requests for a
    /// security key go to `SecurityKeySignIn`, which signs with a USB key itself; the answer is
    /// handed to the page the way a browser would hand it. Other pages keep WebKit's.
    static let webAuthnScript = #"""
    (function () {
      const hosts = \#(signInHostsJSON);
      const host = location.hostname.toLowerCase();
      if (location.protocol !== 'https:' || !hosts.some(h => host === h || host.endsWith('.' + h))) return;
      const container = navigator.credentials;
      const handler = window.webkit && window.webkit.messageHandlers.calsyncSecurityKey;
      if (!container || !handler) return;
      const nativeGet = container.get;

      function bytes(source) {
        if (source instanceof ArrayBuffer) return new Uint8Array(source);
        if (ArrayBuffer.isView(source)) return new Uint8Array(source.buffer, source.byteOffset, source.byteLength);
        throw new TypeError('Expected an ArrayBuffer or a view of one');
      }
      function encode(source) {
        let text = '';
        for (const b of bytes(source)) text += String.fromCharCode(b);
        return btoa(text).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
      }
      function decode(text) {
        const binary = atob(text.replace(/-/g, '+').replace(/_/g, '/'));
        const out = new Uint8Array(binary.length);
        for (let i = 0; i < binary.length; i++) out[i] = binary.charCodeAt(i);
        return out.buffer;
      }
      function abortError(signal) {
        return signal.reason !== undefined ? signal.reason : new DOMException('The operation was aborted.', 'AbortError');
      }
      function credential(reply) {
        const json = {
          id: reply.id, rawId: reply.id, type: 'public-key', authenticatorAttachment: 'cross-platform',
          response: {
            clientDataJSON: reply.clientDataJSON, authenticatorData: reply.authenticatorData,
            signature: reply.signature, userHandle: reply.userHandle || null,
          },
          clientExtensionResults: {},
        };
        return {
          id: reply.id, rawId: decode(reply.id), type: 'public-key', authenticatorAttachment: 'cross-platform',
          response: {
            clientDataJSON: decode(reply.clientDataJSON), authenticatorData: decode(reply.authenticatorData),
            signature: decode(reply.signature), userHandle: reply.userHandle ? decode(reply.userHandle) : null,
          },
          getClientExtensionResults() { return {}; },
          toJSON() { return json; },
        };
      }

      function get(options) {
        if (!options || !options.publicKey) return nativeGet.apply(container, arguments);
        const signal = options.signal;
        if (signal && signal.aborted) return Promise.reject(abortError(signal));
        // Autofill, which a security key can't answer: wait, like a browser with no passkey to
        // offer, until the page gives up on it.
        if (options.mediation === 'conditional') {
          return new Promise((resolve, reject) => {
            if (signal) signal.addEventListener('abort', () => reject(abortError(signal)), { once: true });
          });
        }
        let request;
        try {
          const publicKey = options.publicKey;
          request = {
            challenge: encode(publicKey.challenge),
            rpId: publicKey.rpId ? String(publicKey.rpId) : null,
            allowCredentials: (publicKey.allowCredentials || []).map(c => encode(c.id)),
            userVerification: publicKey.userVerification || 'preferred',
            timeout: typeof publicKey.timeout === 'number' ? publicKey.timeout : null,
          };
        } catch (e) {
          return Promise.reject(e);
        }
        return new Promise((resolve, reject) => {
          function onAbort() {
            handler.postMessage({ action: 'cancel' }).catch(() => {});
            reject(abortError(signal));
          }
          // Once answered, an abort (the page tidying up later) must not cancel a newer request.
          function done() {
            if (signal) signal.removeEventListener('abort', onAbort);
          }
          if (signal) signal.addEventListener('abort', onAbort, { once: true });
          handler.postMessage({ action: 'get', request }).then(reply => {
            done();
            if (reply && reply.error) reject(new DOMException(reply.message || '', reply.error));
            else resolve(credential(reply));
          }, e => {
            done();
            reject(new DOMException(String((e && e.message) || e), 'NotAllowedError'));
          });
        });
      }
      Object.defineProperty(container, 'get', { value: get, configurable: true, writable: true });

      // No passkey on this Mac to offer, as far as the page is concerned.
      const PKC = window.PublicKeyCredential;
      for (const name of ['isUserVerifyingPlatformAuthenticatorAvailable', 'isConditionalMediationAvailable']) {
        try {
          if (PKC) Object.defineProperty(PKC, name, { value: () => Promise.resolve(false), configurable: true, writable: true });
        } catch (e) {}
      }
    })();
    """#

    /// Takes the WebAuthn API out of every other page and frame. There the web view has it but
    /// can't use it, and a sign-in page that looks for it before offering a security key or
    /// passkey (a federated one, like Okta or ADFS) then offers its other methods instead.
    static let hideWebAuthnScript = #"""
    (function () {
      const hosts = \#(signInHostsJSON);
      const host = location.hostname.toLowerCase();
      const signIn = location.protocol === 'https:' && hosts.some(h => host === h || host.endsWith('.' + h));
      if (signIn && window.top === window) return;
      try { delete window.PublicKeyCredential; } catch (e) {}
    })();
    """#

    private static var signInHostsJSON: String {
        "[" + signInHosts.map { "'\($0)'" }.joined(separator: ", ") + "]"
    }
}

extension OutlookWebSource: NSWindowDelegate {
    nonisolated func windowWillClose(_ notification: Notification) {
        MainActor.assumeIsolated {
            signingIn = false
            closeAfterSignIn?.cancel()
            closeAfterSignIn = nil
            if closingQuietly { return }
            // After the window is gone: until then it still counts as open, and a read waits.
            DispatchQueue.main.async { [weak self] in self?.onWindowClosed?() }
        }
    }
}

/// Avoids the retain cycle WKUserContentController creates with its message handlers.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: OutlookWebSource?

    init(_ target: OutlookWebSource) { self.target = target }

    // WebKit delivers script messages on the main thread.
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        MainActor.assumeIsolated { target?.receive(message) }
    }
}

/// `WeakMessageHandler` for messages the page waits for an answer to.
private final class WeakReplyHandler: NSObject, WKScriptMessageHandlerWithReply {
    weak var target: OutlookWebSource?

    init(_ target: OutlookWebSource) { self.target = target }

    func userContentController(
        _ controller: WKUserContentController, didReceive message: WKScriptMessage,
        replyHandler: @escaping (Any?, String?) -> Void
    ) {
        MainActor.assumeIsolated {
            guard let target else { return replyHandler(nil, "The Outlook window is closed.") }
            target.receiveSecurityKey(message, reply: replyHandler)
        }
    }
}
