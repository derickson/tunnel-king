import SwiftUI

struct TunnelEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var tunnel: Tunnel
    let isNew: Bool
    let hosts: [String]
    let onSave: (Tunnel) -> Void

    private var valid: Bool {
        !tunnel.host.trimmingCharacters(in: .whitespaces).isEmpty
        && (1...65535).contains(tunnel.localPort)
        && (tunnel.kind == .socks || ((1...65535).contains(tunnel.remotePort)
            && !tunnel.remoteHost.trimmingCharacters(in: .whitespaces).isEmpty))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(isNew ? "New tunnel" : "Edit tunnel").font(.title2.bold()).padding([.top, .horizontal], 20)
            Form {
                TextField("Name", text: $tunnel.name, prompt: Text("e.g. Kibana"))
                Picker("Type", selection: $tunnel.kind) {
                    ForEach(TunnelKind.allCases) { Text($0.label).tag($0) }
                }
                HStack {
                    TextField("SSH host", text: $tunnel.host, prompt: Text("alias from ~/.ssh/config"))
                    if !hosts.isEmpty {
                        Menu("Choose") {
                            ForEach(hosts, id: \.self) { h in Button(h) { tunnel.host = h } }
                        }
                        .fixedSize()
                    }
                }
                TextField("Local port", value: $tunnel.localPort, format: .number.grouping(.never))
                if tunnel.kind == .local {
                    TextField("Remote host", text: $tunnel.remoteHost, prompt: Text("localhost"))
                    TextField("Remote port", value: $tunnel.remotePort, format: .number.grouping(.never))
                }
                Section {
                    Text(tunnel.shellCommand)
                        .font(.system(.caption, design: .monospaced)).textSelection(.enabled)
                        .foregroundStyle(.secondary)
                } header: { Text("Equivalent command") }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    tunnel.host = tunnel.host.trimmingCharacters(in: .whitespaces)
                    onSave(tunnel); dismiss()
                }
                .keyboardShortcut(.defaultAction).disabled(!valid)
            }
            .padding(20)
        }
        .frame(width: 480)
    }
}
