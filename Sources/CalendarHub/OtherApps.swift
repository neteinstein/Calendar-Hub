import SwiftUI

/// One of the author's other macOS apps, as listed on pedrovicente.pt/my-apps#macos.
struct OtherApp: Identifiable {
    struct Link: Identifiable {
        let title: String
        let symbol: String
        let url: URL
        var id: String { title }
    }

    let name: String
    let summary: String
    /// Stands in for the app's icon, which isn't bundled.
    let symbol: String
    let color: Color
    let links: [Link]
    var id: String { name }

    /// The page the list comes from. Add an app here when one is added there.
    static let allAppsPage = URL(string: "https://www.pedrovicente.pt/my-apps#macos")!

    static let all: [OtherApp] = [
        OtherApp(
            name: "Wind-down",
            summary: "A small menu bar app that winds your Mac down at night, on a schedule you set: the sound mutes, the screen dims and warms, a Focus turns on, the apps that keep you up quit and a gentle reminder says it's time. All back in the morning, with rules for weeknights, weekends or anything else.",
            symbol: "moon.stars.fill",
            color: .indigo,
            links: [
                Link(title: "Install", symbol: "arrow.down.circle", url: URL(string: "https://wind-down.pedrovicente.pt/#install")!),
                Link(title: "Website", symbol: "safari", url: URL(string: "https://wind-down.pedrovicente.pt/")!),
            ]),
        OtherApp(
            name: "Private DNS for macOS",
            summary: "Encrypted DNS from your Mac's menu bar: one click turns on DNS over TLS for every app, with the provider you picked from 24 (Cloudflare, Quad9, Mullvad, NextDNS or your own). Pause it, or set rules per Wi-Fi network.",
            symbol: "lock.shield.fill",
            color: .green,
            links: [
                Link(title: "Install", symbol: "arrow.down.circle",
                     url: URL(string: "https://github.com/neteinstein/MacOS-MenuBar-DNS-Changer/blob/main/docs/download.md")!),
                Link(title: "GitHub", symbol: "chevron.left.forwardslash.chevron.right",
                     url: URL(string: "https://github.com/neteinstein/MacOS-MenuBar-DNS-Changer")!),
            ]),
    ]
}

/// Settings › Other Apps: the author's other macOS apps, each with where to get it. The
/// buttons open the browser; the pane itself loads nothing.
struct OtherAppsTab: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        Form {
            Section {
                ForEach(OtherApp.all) { app in
                    row(app)
                }
            } header: {
                Text("More menu bar apps for your Mac")
            } footer: {
                Text("Made by Pedro Vicente, like Calendar Hub.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                LabeledContent {
                    Button("See all my apps") { openURL(OtherApp.allAppsPage) }
                } label: {
                    Text("Everything else")
                    Text("Mobile apps, watch faces, browser extensions and more, on pedrovicente.pt.")
                }
            }
        }
        .formStyle(.grouped)
    }

    private func row(_ app: OtherApp) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: app.symbol)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(app.color.gradient, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(app.name).font(.headline)
                Text(app.summary)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    ForEach(app.links) { link in
                        Button {
                            openURL(link.url)
                        } label: {
                            Label(link.title, systemImage: link.symbol)
                        }
                        .help(link.url.absoluteString)
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 6)
    }
}
