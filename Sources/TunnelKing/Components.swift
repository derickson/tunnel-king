import SwiftUI

struct StatusDot: View {
    let state: TunnelState
    var body: some View {
        Circle().fill(color).frame(width: 9, height: 9)
            .help(text)
    }
    private var color: Color {
        switch state {
        case .stopped: return .secondary.opacity(0.45)
        case .connecting: return .orange
        case .running: return .green
        case .failed: return .red
        }
    }
    private var text: String {
        switch state {
        case .stopped: return "Off"
        case .connecting: return "Connecting…"
        case .running: return "Connected"
        case .failed(let m): return m
        }
    }
}

/// Copy button that flashes a checkmark.
struct CopyButton: View {
    let text: String
    let action: () -> Void
    @State private var done = false
    var body: some View {
        Button {
            action()
            done = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { done = false }
        } label: {
            Image(systemName: done ? "checkmark" : "doc.on.doc")
                .foregroundStyle(done ? Color.green : Color.secondary)
                .frame(width: 16)
        }
        .buttonStyle(.borderless)
        .help(text)
    }
}
