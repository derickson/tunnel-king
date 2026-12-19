import SwiftUI
import AppKit

struct MenuView: View {
    @EnvironmentObject var m: TunnelManager
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(m.profiles) { p in ProfileSection(profile: p) }
                    if m.profiles.isEmpty {
                        Text("No setups yet. Open the window to dig the first one.")
                            .foregroundStyle(.secondary).font(.callout)
                    }
                }
                .padding(14)
            }
            .frame(maxHeight: 440)
            Divider()
            HStack(spacing: 8) {
                Button("All On") { m.startEverything() }
                Button("All Off") { m.stopAll() }
                Spacer()
                Button("Open Window") {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
                Button("Quit") { m.terminateAllNow(); NSApp.terminate(nil) }
            }
            .padding(10)
        }
        .frame(width: 360)
    }
}

private struct ProfileSection: View {
    @EnvironmentObject var m: TunnelManager
    let profile: Profile

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(profile.name).font(.subheadline.weight(.semibold))
                Text("\(m.activeCount(in: profile))/\(profile.tunnels.count)")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("On") { m.startAll(profile) }.buttonStyle(.link)
                Button("Off") { m.stopAll(profile) }.buttonStyle(.link)
            }
            ForEach(profile.tunnels) { t in
                HStack(spacing: 8) {
                    Toggle("", isOn: m.binding(for: t)).toggleStyle(.switch).labelsHidden().controlSize(.small)
                    StatusDot(state: m.state(t))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(t.displayName).lineLimit(1)
                        if case .failed(let msg) = m.state(t) {
                            Text(msg).font(.caption2).foregroundStyle(.red).lineLimit(2)
                        } else {
                            Text(t.kind == .local ? "localhost:\(t.localPort) → \(t.host):\(t.remotePort)"
                                                  : "SOCKS :\(t.localPort) via \(t.host)")
                                .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    Spacer()
                    CopyButton(text: "Copy: \(t.shellCommand)") { m.copy(t.shellCommand) }
                }
            }
        }
    }
}
