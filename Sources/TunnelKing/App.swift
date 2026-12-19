import SwiftUI
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var signalSources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Clean up on kill / Ctrl-C / logout too, not just a normal Quit.
        for sig in [SIGTERM, SIGINT, SIGHUP] {
            signal(sig, SIG_IGN)
            let src = DispatchSource.makeSignalSource(signal: sig, queue: .main)
            src.setEventHandler {
                MainActor.assumeIsolated { TunnelManager.shared.terminateAllNow() }
                exit(0)
            }
            src.resume()
            signalSources.append(src)
        }
    }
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
            Image(systemName: manager.anyActive ? "baseball.fill" : "baseball")
        }
        .menuBarExtraStyle(.window)
    }
}
