import SwiftUI
import AppKit

struct MainView: View {
    @EnvironmentObject var m: TunnelManager
    @State private var selection: UUID?

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(m.profiles) { p in
                    HStack {
                        Label(p.name, systemImage: "server.rack")
                        Spacer()
                        let n = m.activeCount(in: p)
                        if n > 0 {
                            Text("\(n)").font(.caption.bold()).foregroundStyle(.white)
                                .padding(.horizontal, 6).padding(.vertical, 1)
                                .background(Capsule().fill(.green))
                        }
                    }
                    .tag(p.id)
                    .contextMenu {
                        Button("Duplicate") { m.duplicateProfile(p.id) }
                        Button("Delete", role: .destructive) {
                            m.deleteProfile(p.id)
                            if selection == p.id { selection = m.profiles.first?.id }
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 220)
            .toolbar {
                ToolbarItem {
                    Button { selection = m.addProfile() } label: { Label("Add Setup", systemImage: "plus") }
                        .help("Add a new dev setup")
                }
            }
        } detail: {
            if let id = selection, let p = m.profiles.first(where: { $0.id == id }) {
                ProfileDetail(profile: p)
            } else {
                ContentUnavailableView("Select or add a setup", systemImage: "point.3.connected.trianglepath.dotted")
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Button { m.startEverything() } label: { Label("All On", systemImage: "play.fill") }
                    .help("Start every tunnel in every setup")
                Button { m.stopAll() } label: { Label("All Off", systemImage: "stop.fill") }
                    .help("Stop every tunnel")
                Menu {
                    Button("Reveal config file in Finder") {
                        NSWorkspace.shared.activateFileViewerSelecting([TunnelManager.configURL])
                    }
                    Button("Open config file in editor") { NSWorkspace.shared.open(TunnelManager.configURL) }
                    Button("Reload config from disk") { m.reloadFromDisk() }
                } label: { Label("Config", systemImage: "ellipsis.circle") }
            }
        }
        .onAppear { if selection == nil { selection = m.profiles.first?.id } }
    }
}

private struct ProfileDetail: View {
    @EnvironmentObject var m: TunnelManager
    let profile: Profile
    @State private var editing: Tunnel?
    @State private var isNew = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                TextField("Setup name", text: m.profileNameBinding(profile.id))
                    .textFieldStyle(.plain).font(.title.bold())
                Spacer()
                Button("All On") { m.startAll(profile) }
                Button("All Off") { m.stopAll(profile) }
                Button {
                    m.copyAllCommands(profile)
                } label: { Label("Copy all commands", systemImage: "doc.on.doc") }
                    .help("One ssh command per line")
                Button {
                    isNew = true
                    editing = Tunnel(name: "", host: m.sshHosts.first ?? "", localPort: 8080, remotePort: 8080)
                } label: { Label("Add Tunnel", systemImage: "plus") }
                    .buttonStyle(.borderedProminent)
            }
            .padding(16)
            Divider()
            if profile.tunnels.isEmpty {
                ContentUnavailableView("No tunnels in this setup", systemImage: "arrow.left.arrow.right",
                                       description: Text("Click Add Tunnel to define one."))
            } else {
                List {
                    ForEach(profile.tunnels) { t in
                        TunnelRow(tunnel: t) { isNew = false; editing = t }
                            .contextMenu {
                                Button("Edit…") { isNew = false; editing = t }
                                Button("Copy ssh command") { m.copy(t.shellCommand) }
                                Divider()
                                Button("Delete", role: .destructive) { m.delete(t, from: profile.id) }
                            }
                    }
                    .onMove { m.move(in: profile.id, from: $0, to: $1) }
                }
                .listStyle(.inset)
            }
        }
        .sheet(item: $editing) { t in
            TunnelEditor(tunnel: t, isNew: isNew, hosts: m.sshHosts) { saved in
                m.upsert(saved, in: profile.id)
            }
        }
    }
}

private struct TunnelRow: View {
    @EnvironmentObject var m: TunnelManager
    let tunnel: Tunnel
    let onEdit: () -> Void

    var body: some View {
        let state = m.state(tunnel)
        HStack(spacing: 14) {
            Toggle("", isOn: m.binding(for: tunnel)).toggleStyle(.switch).labelsHidden()
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    StatusDot(state: state)
                    Text(tunnel.displayName).font(.headline)
                }
                Text(tunnel.summary).font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                if case .failed(let msg) = state {
                    Text(msg).font(.caption).foregroundStyle(.red).textSelection(.enabled)
                }
            }
            Spacer()
            if state == .running && tunnel.kind == .local {
                Button {
                    if let url = URL(string: "http://localhost:\(tunnel.localPort)") { NSWorkspace.shared.open(url) }
                } label: { Image(systemName: "safari") }
                .buttonStyle(.borderless).help("Open http://localhost:\(tunnel.localPort)")
            }
            CopyButton(text: "Copy: \(tunnel.shellCommand)") { m.copy(tunnel.shellCommand) }
            Button(action: onEdit) { Image(systemName: "pencil") }
                .buttonStyle(.borderless).help("Edit")
        }
        .padding(.vertical, 6)
    }
}
