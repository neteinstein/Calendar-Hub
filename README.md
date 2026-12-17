<div align="center">

<img src="docs/icon.png" width="128" height="128" alt="Calendar Hub app icon">

# Calendar Hub

**Your secondary calendars' meetings, in your main calendar.**

A small Mac menu bar app that copies the meetings from your other calendars into the one your colleagues book you through, so nobody books you over a meeting they can't see. It also keeps your day in view: the next meeting a click away, a nudge when it starts, and the tasks to prepare it.

[![Version 2.1.26](https://img.shields.io/badge/version-2.1.26-2563EB)](Support/Info.plist)
[![Website](https://img.shields.io/badge/website-calendarhub.pedrovicente.pt-14B8A6)](https://calendarhub.pedrovicente.pt/)
[![Build](https://github.com/neteinstein/Calendar-Hub/actions/workflows/build.yml/badge.svg)](https://github.com/neteinstein/Calendar-Hub/actions/workflows/build.yml)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-111?logo=apple&logoColor=white)
[![Homebrew tap](https://img.shields.io/badge/homebrew-neteinstein%2Ftap-FBB040?logo=homebrew&logoColor=white)](https://github.com/neteinstein/homebrew-tap)
[![Homebrew installs in the last 365 days: calendar-hub 1 + calendar-sync 15](https://img.shields.io/badge/brew%20installs%20(365d)-16-FBB040?logo=homebrew&logoColor=white)](https://formulae.brew.sh/analytics/install/365d/)
[![DMG downloads](https://img.shields.io/github/downloads/neteinstein/Calendar-Hub/total?label=dmg%20downloads&logo=apple&logoColor=white&color=0EA5E9)](https://github.com/neteinstein/Calendar-Hub/releases)
[![License: Sustainable Use 1.0](https://img.shields.io/badge/license-Sustainable%20Use%201.0-8B5CF6)](LICENSE.md)
[![Donate](https://img.shields.io/badge/donate-%E2%99%A5-EC4899)](https://www.pedrovicente.pt/donate)

<a href="https://github.com/neteinstein/Calendar-Hub/raw/main/docs/calendar-hub.mp4">
  <img src="docs/demo.webp" width="860" alt="Calendar Hub demo: Calendar A's meetings fly across into the main calendar as [Calendar A] meeting name, with the Teams link, follow it when one moves or is cancelled, the main calendar shows up in Calendar A as Busy and an Outlook on the web calendar copies across as Busy, then a tour of the menu: Month and List, the meeting alert, tasks and their notes, World Clocks, Meeting Stats, Time Tracking, Share availability and the meeting limit">
</a>

<sub>▶ <a href="https://github.com/neteinstein/Calendar-Hub/raw/main/docs/calendar-hub.mp4">Watch with sound</a> · 40 seconds</sub>

</div>

---

## How to install

You can download [Calendar-Hub.dmg](https://github.com/neteinstein/Calendar-Hub/releases/latest/download/Calendar-Hub.dmg) and follow [Install Calendar Hub](docs/download.md), a step-by-step guide with pictures.

With [Homebrew](https://brew.sh/) via Terminal:

```bash
brew install neteinstein/tap/calendar-hub

brew trust --formula neteinstein/tap/calendar-hub

brew services start neteinstein/tap/calendar-hub
```

The first command installs it.

The second command marks it as trusted since recently Homebrew versions won’t run formula code from a third-party tap (anything outside Homebrew’s own) until the user running brew says they trust it.

The third command starts it now and at every login. It needs macOS 14 or later; more in [Install](#install).

Calendar Hub was called Calendar Sync up to 2.0.19. Coming from `calendar-sync`? See [Coming from Calendar Sync](docs/install.md#coming-from-calendar-sync).

## Why

Booked solid in another calendar. Wide open in your main calendar.

When your meetings live in a secondary calendar (another company's account, a second job, a personal calendar), your main calendar says you're free all day. Calendar Hub copies each meeting across as **`[Calendar A] Sprint planning`**, with its join link, and keeps the copy right when the meeting moves or is cancelled.

## A look around

### The menu

<table>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-month-dark.webp">
  <img src="docs/screenshots/menu-month-light.webp" alt="The menu's month view: the next meeting with a Join button above a month grid with a dot per calendar, and a note that today's meetings reach the 4h limit">
</picture>
<b>Month.</b> The next meeting with a countdown and <b>Join</b>, and the month with a dot for each calendar that has meetings that day. Click a day for its meetings.
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-list-dark.webp">
  <img src="docs/screenshots/menu-list-light.webp" alt="The menu's list view: today's meetings with a red line at the current time">
</picture>
<b>List.</b> Opens at today, with a line at the current time, the finished meetings folded away, and <b>Join</b> as a meeting comes up.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-tasks-dark.webp">
  <img src="docs/screenshots/menu-tasks-light.webp" alt="The menu's Tasks view: today's tasks, two of them to prepare Design review, each with its next nudge">
</picture>
<b>Tasks.</b> Tasks and reminders, kept in Reminders. Tie one to a meeting to prepare it, and set nudges to get it done. They move with the meeting, show on its alert, and on their day in Month and List.
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-clocks-dark.webp">
  <img src="docs/screenshots/menu-clocks-light.webp" alt="World Clocks: the time in Lisbon, New York, São Paulo and Berlin, each colored by working time, off work or night, above a chart of the day showing everyone works 14:00 to 16:00">
</picture>
<b>World Clocks.</b> The time in the cities you work with, green while they're at work. Type a time, or drag across the chart, to see it on every clock, and see when everyone's working hours overlap.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-stats-dark.webp">
  <img src="docs/screenshots/menu-stats-light.webp" alt="Meeting Stats: hours in meetings per day, a chart of the last two weeks, insights and the year pictured as a walk from Lisbon to Paris">
</picture>
<b>Stats.</b> Where your week goes: hours in meetings, the last two weeks, your busiest day, the free time left today, and a year of it pictured as a trip.
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-stats-calendars-dark.webp">
  <img src="docs/screenshots/menu-stats-calendars-light.webp" alt="Meeting Stats by calendar: last week's and last month's hours for Client X, Calendar A and Work's own meetings, and the last two weeks stacked by calendar">
</picture>
<b>Stats by calendar.</b> Each calendar side by side, your main calendar's own meetings included: where your hours go across clients.
</td>
</tr>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-availability-dark.webp">
  <img src="docs/screenshots/menu-availability-light.webp" alt="Share availability: the next three days' free times in New York time, within both people's working hours, ready to copy">
</picture>
<b>Share availability.</b> Answer "when are you free?" in one click: the free time in all your calendars over the next days, in the other person's time zone, as text to paste into an email or chat. Or right-click the menu bar item to copy it without opening the menu.
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-time-dark.webp">
  <img src="docs/screenshots/menu-time-light.webp" alt="Time Tracking: the timer running for Client X, today's time per client with two stretches not logged, each with Assign, and this week's time per client with Export CSV">
</picture>
<b>Time Tracking.</b> Your day per client, for timesheets: meetings count by themselves, a timer covers the rest, and the time nobody logged is listed to assign. Export a week or a month as CSV. Off until you turn it on.
</td>
</tr>
</table>

### Task notes

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/task-notes-dark.webp">
  <img src="docs/screenshots/task-notes-light.webp" width="560" alt="A task's notes window: Read the design doc, for Design review, with notes in Markdown: a heading, a list, a checklist, a quote and a link">
</picture>

Open a task's notes in a window of their own: Markdown, formatted as you type, with buttons for headings, bold, lists, checklists and links. They're saved in the reminder's notes, so Reminders has them too.

### When a meeting starts

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/alert-dark.webp">
  <img src="docs/screenshots/alert-light.webp" width="860" alt="The full-screen meeting alert: Design review starts in 0:59, with two tasks to prepare it, Join call, Go to Room 2.04, Ignore and Remind me in 1 minute">
</picture>

The screen blurs and a card counts down to the start, with the meeting's open tasks **to prepare**, and **Join call** (⏎), **Go to** the room, **Ignore** (esc) or **Remind me in 1 minute**. Any other key, or a click anywhere but the buttons, ignores it too. It's on unless you turn it off, and each meeting alerts once.

### In the menu bar

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/menu-bar-dark.webp">
  <img src="docs/screenshots/menu-bar-light.webp" width="520" alt="The menu bar item showing the date, showing Design review · 13m, the same with a progress bar under it, and Time Tracking's timer for Client X">
</picture>

Today's date, or, if you like, the next meeting and the minutes left when it's 15 minutes away, with a bar under it that fills as the meeting runs, and Time Tracking's running timer.

### Settings

<table>
<tr>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-calendars-dark.webp">
  <img src="docs/screenshots/settings-calendars-light.webp" alt="Settings, Secondary Calendars: each calendar with when it last synced and how many copies it has">
</picture>
</td>
<td width="50%" valign="top">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-menuBar-dark.webp">
  <img src="docs/screenshots/settings-menuBar-light.webp" alt="Settings, Menu bar: the month calendar and event list, and the next meeting in the menu bar">
</picture>
</td>
</tr>
</table>

<details>
<summary><b>The other panes</b></summary>
<br>

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-general-dark.webp">
  <img src="docs/screenshots/settings-general-light.webp" width="640" alt="Settings, General: main calendar, how far ahead and how often to sync, what's copied">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-twoWaySync-dark.webp">
  <img src="docs/screenshots/settings-twoWaySync-light.webp" width="640" alt="Settings, Two way sync: show the main calendar as Busy in the secondary calendars">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-alerts-dark.webp">
  <img src="docs/screenshots/settings-alerts-light.webp" width="640" alt="Settings, Meeting alerts: the full-screen alert and how early it shows">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-meetingStats-dark.webp">
  <img src="docs/screenshots/settings-meetingStats-light.webp" width="640" alt="Settings, Meeting Stats: the Stats view in the menu, and the working hours meetings are measured against">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-meetingLimit-dark.webp">
  <img src="docs/screenshots/settings-meetingLimit-light.webp" width="640" alt="Settings, Meeting limit: the hours of meetings a day, marking the rest of a full day as Busy, and the secondary calendars that get it too">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-tasks-dark.webp">
  <img src="docs/screenshots/settings-tasks-light.webp" width="640" alt="Settings, Tasks: the Tasks view in the menu, the Reminders list tasks are kept in, and the nudges new tasks get">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-worldClocks-dark.webp">
  <img src="docs/screenshots/settings-worldClocks-light.webp" width="640" alt="Settings, World Clocks: the World Clocks view in the menu, your working hours, and the cities, starting with where you are, each with its name, time zone, time and working hours">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-timeTracking-dark.webp">
  <img src="docs/screenshots/settings-timeTracking-light.webp" width="640" alt="Settings, Time Tracking: the Time Tracking view in the menu, and what's tracked: meetings, the timer, the timer in the menu bar and untracked time">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-shareAvailability-dark.webp">
  <img src="docs/screenshots/settings-shareAvailability-light.webp" width="640" alt="Settings, Share availability: the menu's Share availability, your free times in someone else's time zone, ready to copy">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-about-dark.webp">
  <img src="docs/screenshots/settings-about-light.webp" width="640" alt="Settings, About: version, update check, feedback and donations">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-otherApps-dark.webp">
  <img src="docs/screenshots/settings-otherApps-light.webp" width="640" alt="Settings, Other Apps: Wind-down and Private DNS for macOS, the author's other Mac apps, each with where to install it">
</picture>

</details>

<sub>Screenshots show sample calendars.</sub>

## What it does

- **Copies your meetings across**, titled by the calendar they came from or a prefix you choose, with the Teams, Zoom, Google Meet or Webex link, so **Join** works from your main calendar.
- **Keeps the copies right:** moved meetings move, cancelled ones disappear, and recurring meetings just work.
- **Warns about overlaps**, if you turn it on in Settings › Meeting alerts: when a sync adds or moves a copy onto another meeting in your main calendar, the menu and a notification say so ("Thu 14:00: [Calendar A] Sprint planning overlaps Design review"). Meetings that already overlapped aren't reported again.
- **Reads calendars your Mac can't add:** sign in to **Outlook on the web** or **Google Calendar on the web** once in the app, or subscribe to a published **.ics** link. Outlook and Google work in English, Portuguese, French, German, Spanish and Italian. An Outlook calendar you can add to the Mac (Internet Accounts › Microsoft Exchange) can be picked from Calendar.app instead, with no sign-in in the app.
- **Hides meeting names** for a calendar if you'd rather: its copies read `[Calendar A] Busy`. On from the start for Outlook on the web calendars. The join link can be left out too, so nothing but the time crosses over.
- **Colors each calendar** in the menu and the alerts as Calendar.app does, or in a color you pick for it in Settings.
- **Syncs both ways**, if you like: your main calendar shows as **Busy** in your secondary calendars, with nothing else in it, not even alerts, so a meeting doesn't notify you twice.
- **Keeps your tasks** in a Tasks view and on their day in Month and List, as reminders in Reminders, so they're on your iPhone too and stay if you remove the app. A task can be for a meeting, moves with it, nudges you when you say, has notes in Markdown, and can go in a category, each in its own color, to show one category at a time.
- **Limits your meetings a day**, if you like: when a day reaches the hours you set, across every calendar, the menu says so ("Tomorrow: 5h 20m of meetings, over your 5h limit"), and the free time left in its working hours can become **Busy** in your main calendar, and in the secondary calendars you pick, so nobody books more.
- **Compares time zones** in a World Clocks view: the time in the cities you work with, green during working hours, at any time you pick, and when everyone's working hours overlap.
- **Shares your availability:** your free times across every calendar, for the next three working days, this week or next week, in the other person's time zone and, if you like, only while they're working too, copied as text to paste anywhere. Right-click the menu bar item to copy it straight away. Nothing leaves your Mac until you paste it.
- **Tracks your time per client**, if you turn it on: meetings logged to the calendar they came from, a timer for the rest, the working time nobody logged listed to assign, and a week or a month as CSV for your timesheet: every entry, totals per client for an invoice, or one client's entries.
- **Takes meeting notes:** right-click a meeting for **Take Meeting Notes**, kept as a task for the meeting with its notes in Markdown. **Make Tasks** turns the notes' open checklist items into tasks for the meeting.
- **Starts your day**, if you like: a morning summary when your working day starts, with the hours of meetings, the first one, the tasks due and what's left of your meeting limit. And it can turn a **Focus** on during meetings, through two shortcuts you make in Shortcuts.
- **Works with Shortcuts:** Get Next Meeting, Join Next Meeting, Copy Availability, Start and Stop the timer, Add Task and Sync Now are actions in the Shortcuts app and for Siri, and `calendarhub://` links do the same from anywhere (`calendarhub://join`, `calendarhub://availability?span=thisWeek`, `calendarhub://timer/start?client=Client%20X`, `calendarhub://timer/stop`, `calendarhub://task/new?title=…`, `calendarhub://sync`). The Shortcuts actions need the app built with Xcode, as the download is; a Homebrew build with just the command line tools has the links.
- **Has a desktop widget**, if you turn it on: the next meeting with a countdown and today's meetings, on the desktop or in Notification Center.
- **Stays out of the way:** it never copies attendees, so no invites go out, never copies its own copies back, and leaves copies alone when a calendar can't be read.

## What leaves your Mac, and where it ends up

Copying a meeting from one calendar into another puts data from one organization on another's server, so here is exactly what moves. Nothing goes anywhere else: the app has no server, no analytics and no crash reporting.

| What | Where it ends up | When |
|---|---|---|
| The secondary calendar's name (or the prefix you typed for it), the meeting's start and end, and a hashed tag | Your main calendar's server (Exchange, Google, iCloud, …) | Every copy. The tag is a hash, so it says nothing about the meeting. |
| The meeting's name | Same | Unless **Hide meeting names** is on for that calendar. It's on from the start for Outlook on the web calendars. |
| The join link (Teams, Zoom, Google Meet, Webex) | Same | Unless **Copy the meeting link** is off for that calendar. A Teams link names the organization and the organizer, and a Zoom link can carry the passcode. |
| The meeting's location and description | Same | Only with **Copy location and description** on, and never while names are hidden. |
| A **Busy** block with the time and a description that says "Busy" plus an opaque code | Each secondary calendar you chose | Only with **Two way sync** on. No title, link, location, attendees or alerts, and nothing that names the app. |
| A **Busy** block over a full day's free time, with a description that names Calendar Hub and the day | Your main calendar's server, and each secondary calendar you chose to mark full days in (there as a plain Busy event, like the ones above) | Only with **Mark the rest of the day as Busy** on in Meeting limit, on a day that reaches your limit. |
| A task's title and notes, and the name and start of the meeting it's for | Your Reminders account (iCloud, say) | Only for tasks you make in the Tasks view. |
| Time Tracking's log: the timer's time, time you assigned and meetings you gave to another client, each with its client's name | A file in the app's Application Support folder, on this Mac only, readable only by you | Only with **Time Tracking** on, once you log something. Turning it off asks whether to keep or delete it. |
| A CSV of your logged time, with your meetings' titles | Where you save it | Only when you **Export CSV**. Calendars with **Hide meeting names** on have no titles in it. |
| Your Outlook on the web or Google Calendar sign-in | The app's own WebKit folder in your Library, on this Mac | Only for Outlook on the web and Google Calendar on the web calendars. See [Outlook on the web](docs/outlook-on-the-web.md). |
| Google Calendar's export of the account's calendars | A folder only you can read, deleted as soon as it's read | Each time a Google Calendar on the web calendar is read. Only the account's own calendar is used. |
| Today's and tomorrow's meetings in your main calendar: titles, times, join links and calendar names | A file in the app's Application Support folder, on this Mac only, readable only by you, for the desktop widget | Only with the desktop widget on in Settings › Menu bar. Turning it off deletes the file. |
| An overlap warning or the morning summary, with meeting and task titles | A macOS notification on this Mac | Only when a sync makes an overlap (with the warning on), with the morning summary on, or with meeting alerts shown as notifications. |
| One request for the newest version number | GitHub, over HTTPS | Once a day, and when you check in Settings › About. GitHub sees your IP address, nothing else. |

Nothing identifies a meeting in the system log: the app logs counts and times, not names. Email addresses, such as a calendar named after its account, are hidden in the log, so it can go into a public issue.

## Install

With [Homebrew](https://brew.sh/):

```bash
brew install neteinstein/tap/calendar-hub
```

It needs macOS 14 or later and the Xcode command line tools, or on macOS 27 and later Xcode itself: Homebrew builds the app on your Mac. No Terminal, or no Xcode? [Download](#download) the app instead.

### Run it

Once:

```bash
open "$(brew --prefix)/opt/calendar-hub/Calendar Hub.app"
```

Or every time you log in:

```bash
brew services start neteinstein/tap/calendar-hub
```

The first time it runs, it links itself into your Applications folder, so you can also open it from Finder or the Dock.

### Download

No Homebrew or Terminal needed: [Install Calendar Hub](docs/download.md) walks through downloading [Calendar-Hub.dmg](https://github.com/neteinstein/Calendar-Hub/releases/latest/download/Calendar-Hub.dmg), dragging it into Applications and allowing it the first time (it isn't signed by Apple), with pictures. Send that page to anyone who isn't technical.

### Set it up

1. Allow calendar access when macOS asks.
2. Open **Settings…** from the menu bar icon, and in **General** choose your main calendar.
3. In **Secondary Calendars**, add the calendars to copy from.

That's it. It syncs every 15 minutes, and calendars in Calendar.app within seconds of a change.

### Update

```bash
brew update && brew upgrade calendar-hub
```

Then restart it with `brew services restart calendar-hub`, or just open it again: the new version takes over from the old copy. Or let the app do it: it checks for a new version once a day, and when there is one, a blue **update** button appears next to **Sync now** in the menu. Click it and Terminal runs these commands and restarts the app. More in [Install and update](docs/install.md), including building from source.

## Feedback and issues

Found a bug, or have an idea? [Open an issue](https://github.com/neteinstein/Calendar-Hub/issues). Settings › About › **Send feedback or report a bug** takes you there too.

To help track a problem down, click **Enable debug logs** next to it. A **Logs** pane appears in Settings and shows what Calendar Hub does as it happens: syncs, calendars read, alerts. **Send feedback** then opens a new issue with the log's newest lines filled in, and copies the whole log to the clipboard. Email addresses in it are hidden: each shows as a tag such as `<email 3f2a>`, the same on every line, so the lines about one calendar still match up. While logging is on, the log is also saved to `~/Library/Logs/Calendar Hub/debug.log` (**Show in Finder** in Logs), so it keeps the lines from earlier launches, including one that crashed. The log stays on your Mac until you send it; **Turn off** in Logs stops logging and deletes it.

## Common issues

### The app closes as soon as I open it

First check whether another copy is already running. Only one copy runs at a time, so a second copy (from `brew services` and **Open at login** together, say) quits straight away and asks the running one to show its menu bar icon:

```bash
pgrep -lf CalendarHub
```

```bash
brew services list | grep calendar-hub
```

If no other copy is running, turn on debug logging from Terminal, since you can't reach Settings. Then open the app again:

```bash
defaults write org.neteinstein.calendarhub debugLogging -bool true
```

The log is saved to `~/Library/Logs/Calendar Hub/debug.log`. Attach it to a [new issue](https://github.com/neteinstein/Calendar-Hub/issues/new), together with the crash report if there is one. You can find the report in Console.app under **Crash Reports** (search for `CalendarHub`), or list the reports with:

```bash
ls -t ~/Library/Logs/DiagnosticReports | grep -i calendarhub
```

To see the app's lines in the system log, even with debug logging off, run this right after it closes:

```bash
log show --last 5m --predicate 'process == "CalendarHub"' --info --debug
```

Starting the app from Terminal prints everything, crash messages included:

```bash
"$(brew --prefix)/opt/calendar-hub/Calendar Hub.app/Contents/MacOS/CalendarHub"
```

To turn debug logging off again, use **Turn off** in Settings › Logs, or run `defaults write org.neteinstein.calendarhub debugLogging -bool false`.

### Meetings show up twice, and I use the app on two Macs

Each Mac gives a secondary calendar its own id, so before 2.0.36 two Macs copying the same calendar into one main calendar each made their own copy of every meeting. Now each Mac uses the other's copies: update both Macs and the duplicates go on the next sync. Give the calendar the **same name** on both Macs, since copies are only recognised by a calendar of the same name, and keep its settings the same, or each Mac will update the copies its own way. See [how it works](docs/how-it-works.md#copies).

## Learn more

- [Install and update](docs/install.md): Homebrew in detail, opening at login, building from source, a separate admin account, and a missing menu bar icon.
- [How it works](docs/how-it-works.md): how copies are made and matched, two way sync, the menu, the alert, tasks, Meeting Stats and the meeting limit in detail, and known limits.
- [Outlook on the web](docs/outlook-on-the-web.md): how the app reads (and can write to) a browser-only Outlook calendar, what to check first, and when to add Outlook to Calendar.app instead.
- [Development](docs/development.md): tests, how the code is laid out, screenshots and releases.

## License

Calendar Hub is source-available under the [Sustainable Use License 1.0](LICENSE.md) (SPDX `SUL-1.0`). You can use and change it for free, for personal use or at work, **including commercially** for your own business. You can share it, with or without your changes, as long as you do so for free and for noncommercial purposes. Selling it, building a product or service from it, or including it in one needs a separate licence from the author.

Copyright (c) 2026 Pedro Vicente (https://github.com/neteinstein)

<div align="center">
<br>
<sub>Demo video made with <a href="https://github.com/latent-spaces/brag">/brag</a>.</sub>
</div>
