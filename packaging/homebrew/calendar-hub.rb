# Homebrew formula for Calendar Hub. Lives in the neteinstein/homebrew-tap repository as
# Formula/calendar-hub.rb; the copy here is the source it's updated from. The tap's copy is
# authoritative for url/version/sha256: a release can only be pinned there, after the commit
# it points at exists, so this copy's pin is one release behind by nature.
#
# Install:
#   brew install neteinstein/tap/calendar-hub         # pinned version below
#   brew install --HEAD neteinstein/tap/calendar-hub  # latest main
#
# Releasing a new version: point `url` at the new commit (or tag) archive, update `version`
# to match Support/Info.plist, and set `sha256` to the output of
#   curl -L <url> | shasum -a 256
class CalendarHub < Formula
  desc "Menu bar app that copies secondary-calendar meetings into your main calendar"
  homepage "https://github.com/neteinstein/Calendar-Hub"
  url "https://github.com/neteinstein/Calendar-Hub/archive/6553dc30bd4f34ec333225ebf7e69f61c05e402d.tar.gz"
  version "0.1.0"
  sha256 "6a692331352ba3412d1231a98ef53c2d75e3c1d1a1671d696cd00dba0758039f"
  license "SUL-1.0"
  head "https://github.com/neteinstein/Calendar-Hub.git", branch: "main"

  depends_on macos: :sonoma

  # On macOS 27 and later, SwiftUI's @State is a macro, and the compiler plugin that expands it
  # comes with Xcode, not with the Command Line Tools. Without Xcode, Homebrew says so instead of
  # failing on compiler errors. scripts/build-app.sh then builds with that Xcode even when
  # xcode-select still points at the Command Line Tools.
  on_golden_gate :or_newer do
    depends_on xcode: :build
  end

  def install
    # Builds with the system Swift toolchain (up to macOS 26, the Xcode 15+ command line tools
    # are enough) and ad-hoc signs, exactly like a manual source build. SwiftPM's own sandbox
    # can't nest inside Homebrew's build sandbox ("sandbox_apply: Operation not permitted").
    system "scripts/build-app.sh", "--disable-sandbox"
    prefix.install "build/Calendar Hub.app"
    # Until 2.0.19 the app was Calendar Sync, formula calendar-sync. Its update script and
    # ~/Applications link open "Calendar Sync.app" under the opt path, which Homebrew keeps
    # pointing here after the rename, so that name opens Calendar Hub too.
    prefix.install_symlink prefix/"Calendar Hub.app" => "Calendar Sync.app"
  end

  def caveats
    <<~EOS
      Calendar Hub is a menu bar app. To start it once:
        open "#{opt_prefix}/Calendar Hub.app"

      The first time it runs, the app links itself into ~/Applications,
      unless /Applications already has it. The link goes through
      #{opt_prefix}, so it opens the newest version
      after brew upgrade. Finder and the Dock treat it as the app; Spotlight
      and Launchpad don't list linked apps. Remove the link and it stays
      removed. To link it into /Applications instead, from an account that
      can write there:
        ln -s "#{opt_prefix}/Calendar Hub.app" /Applications/
      brew uninstall leaves the link behind:
        rm ~/Applications/"Calendar Hub.app"

      To start it at every login, use brew services (below) rather than
      "Open at login" in the app's Settings. The service runs the app from
      #{opt_prefix}, which keeps pointing at the newest version
      after brew upgrade. Leave the in-app switch off: only one copy runs at a
      time, so a second login item would just start and quit.

      Run brew services as the user who logs in to the desktop, even when
      Homebrew belongs to a separate admin account: from an account that
      isn't logged in, it fails with "Domain does not support specified
      action". If Homebrew then refuses to load the formula from an
      untrusted tap, run this from your account first:
        brew trust --formula neteinstein/tap/calendar-hub

      brew upgrade doesn't restart a running Calendar Hub: it keeps
      running the old version until the new one starts, which has the old
      copy quit and takes its place. If you started it with brew services:
        brew services restart calendar-hub
      If you opened it yourself:
        open "#{opt_prefix}/Calendar Hub.app"

      Coming from calendar-sync (the app's name up to 2.0.19)? Calendar Hub
      brings your settings, tasks and Outlook sign-in across the first time
      it runs. brew services doesn't move the old service, so start the new
      one and remove the old:
        brew services start calendar-hub
        launchctl bootout gui/$(id -u)/homebrew.mxcl.calendar-sync
        rm ~/Library/LaunchAgents/homebrew.mxcl.calendar-sync.plist
      If "Open at login" was on in Settings, switch it on again.

      The build is ad-hoc signed, so macOS asks for calendar access (and
      Reminders access, once you open Tasks) again after each upgrade. Your
      settings and tasks are kept.
    EOS
  end

  service do
    run opt_prefix/"Calendar Hub.app/Contents/MacOS/CalendarHub"
    process_type :interactive
  end

  test do
    assert_path_exists prefix/"Calendar Hub.app/Contents/MacOS/CalendarHub"
  end
end
