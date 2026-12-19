import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated { TunnelManager.shared.terminateAllNow() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

@main
struct TunnelKingApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var manager = TunnelManager.shared

    var body: some Scene {
        Window("Tunnel King", id: "main") {
            MainView()
                .environmentObject(manager)
                .frame(minWidth: 780, minHeight: 460)
        }
        .defaultSize(width: 900, height: 560)

        MenuBarExtra {
            MenuView().environmentObject(manager)
        } label: {
            Image(systemName: manager.anyActive
                  ? "point.3.filled.connected.trianglepath.dotted"
                  : "point.3.connected.trianglepath.dotted")
        }
        .menuBarExtraStyle(.window)
    }
}
