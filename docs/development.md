# Development

[← Back to the README](../README.md)

```bash
swift test
```

The tests cover the sync rules: titles, meeting links, details, moves, deletes, filters, no loops, one copy of an invitation sent to two calendars, per-calendar intervals, the Outlook data parser and the Outlook Busy-event requests, the menu's date and text helpers, and tasks: nudge times, sections and following a moved event, and the notes' Markdown styling and editing. They run on Linux too. CI builds the app and runs the tests on macOS for every push.

To build and run the app, see [From source](install.md#from-source).

| Folder | What's in it |
|---|---|
| [`Sources/CalendarHubCore`](../Sources/CalendarHubCore) | Platform-independent rules: `SyncPlanner` (what to add, update and remove), `SameInvite` (one invitation found in two calendars), `SyncSchedule` (which calendars are due), `CopyFormatter` (titles and notes), `MeetingLink`, `CopyMarker`, `HTMLText`, `MenuCalendar`, `MeetingStats`, `WorldClocks` and `TimeTracking` (the menu's dates, countdowns, stats, world clocks and time per client), `Tasks` (tasks, nudges, their link to an event, and `TaskPlanner`, which sorts them and moves them with their event), `Markdown` (how the notes window styles and edits Markdown), `OutlookWebParser` and `OutlookWebWriter` (the requests that write Busy events to Outlook on the web), `ICalendar` (Google Calendar's .ics export, recurring events expanded), `SyncOverlaps` (overlaps a sync makes), `MorningSummary`, `MeetingNotes` and `WidgetSnapshot` (what the desktop widget shows) |
| [`Sources/CalendarHub`](../Sources/CalendarHub) | The macOS app: `EventKitBridge` (Calendar.app), `OutlookWebSource` and `GoogleWebSource` (built-in Outlook and Google Calendar browsers), `AppActions` and `ShortcutsIntents` (Shortcuts actions and `calendarhub://` links), `WidgetFeed` (the widget's data), `Notifier` (notifications), `SyncController` (scheduling), `EventAlertController` (the full-screen alert), `TaskStore` (tasks in Reminders), `TaskNotesWindow` and `MarkdownEditor` (a task's notes), `DemoMode` (sample calendars and screenshots) and the SwiftUI views |
| [`Sources/CalendarHubWidget`](../Sources/CalendarHubWidget) | The desktop widget, an app extension that `build-app.sh` puts in the app's PlugIns folder |
| [`Tests`](../Tests) | Unit tests for the core |
| [`scripts/build-app.sh`](../scripts/build-app.sh) | Builds and signs `Calendar Hub.app` with its widget, and, when full Xcode is installed, the metadata that puts its actions in Shortcuts. With the macOS 27 SDK it builds with Xcode even when the command line tools are selected, since they can't expand SwiftUI's `@State` |
| [`scripts/screenshots.sh`](../scripts/screenshots.sh) | Renders the README's screenshots |
| [`site`](../site) and [`scripts/build-site.sh`](../scripts/build-site.sh) | The landing page on GitHub Pages, and the script that builds it |

## Screenshots

```bash
scripts/screenshots.sh
```

Renders `docs/screenshots/*.webp`: the menu (Month, List, Tasks, World Clocks, Stats, Stats by calendar, Share availability and Time Tracking), the meeting alert, a task's notes window, the menu bar item and each Settings pane, in light and dark. The app draws them itself, with sample calendars (Work, Calendar A and Client X) and sample tasks in place of yours, so nothing from your own calendars ends up in them, and it runs next to a copy you already have open, and next to runs from other checkouts. Today's sample meetings sit around the current time, so run it during the day. It needs `cwebp` (`brew install webp`). Run it after changing how the menu, the alert or Settings look, and commit the new images.

To try the app with the sample calendars, start it with `CALENDAR_HUB_DEMO=1`:

```bash
open -n --env CALENDAR_HUB_DEMO=1 "build/Calendar Hub.app"
```

It reads nothing from Calendar.app or Reminders, writes nothing, keeps its settings apart from yours and from other demos' (and removes them when it quits) and shows no alerts.

## Website

The landing page at [calendarhub.pedrovicente.pt](https://calendarhub.pedrovicente.pt/) is [`site/index.html`](../site/index.html): one page with its CSS and script inline, and nothing loaded from other sites. `scripts/build-site.sh` builds it into `build/site`, adding the icon, the screenshots, the install pictures and the demo video from `docs`, and the version from `Support/Info.plist`. To look at it:

```bash
scripts/build-site.sh && python3 -m http.server -d build/site 8000
```

Then open http://localhost:8000. The [Pages workflow](../.github/workflows/pages.yml) builds and publishes it when `site`, `docs`, the version or the script change on `main`, so new screenshots and each new version reach it by themselves. The page's words are its own, though: when a feature is added or changes, update the page along with the README. The repository's Pages setting must have **GitHub Actions** as its source and `calendarhub.pedrovicente.pt` as its custom domain, which a CNAME record in the `pedrovicente.pt` DNS points at `neteinstein.github.io`. Pages publishes from a workflow, so the domain lives in that setting, not in a `CNAME` file.

## Releases

Every change that lands on `main` is a new version, and Homebrew users get it once the tap serves it. [AGENTS.md](../AGENTS.md) has the steps: the version bump, the README badge, and the PR on [neteinstein/homebrew-tap](https://github.com/neteinstein/homebrew-tap).
