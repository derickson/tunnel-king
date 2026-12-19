import Foundation
import SwiftUI
import AppKit
import Darwin

@MainActor
final class TunnelManager: ObservableObject {
    static let shared = TunnelManager()

    @Published var profiles: [Profile] = [] { didSet { if loaded { save() } } }
    @Published private(set) var states: [UUID: TunnelState] = [:]
    let sshHosts: [String] = SSHConfig.hosts()

    private var processes: [UUID: Process] = [:]
    private var loaded = false

    static let configURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TunnelKing", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("config.json")
    }()

    init() {
        load()
        reapOrphans()
    }

    /// ssh tunnels left behind by a previous run that was force-quit or crashed.
    /// They carry our exact argument signature and have been adopted by launchd (ppid 1).
    private func reapOrphans() {
        let ps = Process()
        ps.executableURL = URL(fileURLWithPath: "/bin/ps")
        ps.arguments = ["-axo", "pid=,ppid=,command="]
        let out = Pipe()
        ps.standardOutput = out
        guard (try? ps.run()) != nil else { return }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        ps.waitUntilExit()
        let signature = "/usr/bin/ssh -N -o ExitOnForwardFailure=yes -o BatchMode=yes"
        for line in String(decoding: data, as: UTF8.self).split(separator: "\n") {
            let parts = line.split(separator: " ", maxSplits: 2, omittingEmptySubsequences: true)
            guard parts.count == 3, parts[1] == "1", parts[2].hasPrefix(signature),
                  let pid = Int32(parts[0]) else { continue }
            kill(pid, SIGTERM)
        }
    }

    // MARK: Persistence

    func load() {
        loaded = false
        if let data = try? Data(contentsOf: Self.configURL),
           let cfg = try? JSONDecoder().decode(Config.self, from: data) {
            profiles = cfg.profiles
        } else if !FileManager.default.fileExists(atPath: Self.configURL.path) {
            let host = sshHosts.first ?? "my-server"
            profiles = [Profile(name: "Example dev setup", tunnels: [
                Tunnel(name: "Web app", host: host, localPort: 8080, remotePort: 3000)
            ])]
            loaded = true; save()
        }
        loaded = true
    }

    func save() {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? enc.encode(Config(profiles: profiles)) {
            try? data.write(to: Self.configURL, options: .atomic)
        }
    }

    func reloadFromDisk() {
        stopAll()
        load()
    }

    // MARK: State

    func state(_ t: Tunnel) -> TunnelState { states[t.id] ?? .stopped }
    func isActive(_ id: UUID) -> Bool { states[id]?.isActive ?? false }
    var anyActive: Bool { states.values.contains { $0.isActive } }
    func activeCount(in p: Profile) -> Int { p.tunnels.filter { isActive($0.id) }.count }

    func binding(for t: Tunnel) -> Binding<Bool> {
        Binding(get: { self.isActive(t.id) },
                set: { $0 ? self.start(t) : self.stop(t) })
    }

    // MARK: Start / stop

    func start(_ t: Tunnel) {
        guard !isActive(t.id) else { return }
        guard portIsFree(t.localPort) else {
            states[t.id] = .failed("Local port \(t.localPort) is already in use")
            return
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ssh")
        p.arguments = t.sshArguments
        let err = Pipe()
        p.standardError = err
        p.standardOutput = FileHandle.nullDevice
        p.standardInput = FileHandle.nullDevice
        let id = t.id
        p.terminationHandler = { [weak self] proc in
            let data = err.fileHandleForReading.readDataToEndOfFile()
            let msg = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            let status = proc.terminationStatus
            Task { @MainActor in self?.didExit(id, proc, status: status, message: msg) }
        }
        do { try p.run() } catch {
            states[id] = .failed("Could not launch ssh: \(error.localizedDescription)")
            return
        }
        processes[id] = p
        states[id] = .connecting
        Task { await waitUntilListening(t, p) }
    }

    func stop(_ t: Tunnel) {
        guard let p = processes.removeValue(forKey: t.id) else {
            states[t.id] = .stopped; return
        }
        states[t.id] = .stopped
        p.terminate()
    }

    func startAll(_ profile: Profile) { profile.tunnels.forEach(start) }
    func stopAll(_ profile: Profile) { profile.tunnels.forEach(stop) }
    func startEverything() { profiles.forEach(startAll) }
    func stopAll() { profiles.forEach(stopAll) }

    /// Called at app quit so no orphaned ssh processes linger.
    func terminateAllNow() {
        for (_, p) in processes { p.terminate() }
        processes.removeAll()
    }

    private func didExit(_ id: UUID, _ proc: Process, status: Int32, message: String) {
        guard processes[id] === proc else { return }   // stale, or stopped on purpose
        processes[id] = nil
        if status == 0 { states[id] = .stopped; return }
        let lines = message.split(whereSeparator: \.isNewline).suffix(3).joined(separator: "\n")
        states[id] = .failed(lines.isEmpty ? "ssh exited with status \(status)" : lines)
    }

    private func waitUntilListening(_ t: Tunnel, _ p: Process) async {
        for _ in 0..<150 {                       // up to ~15 s
            guard processes[t.id] === p, p.isRunning else { return }
            if !portIsFree(t.localPort) { states[t.id] = .running; return }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        guard processes[t.id] === p else { return }
        processes[t.id] = nil
        p.terminate()
        states[t.id] = .failed("Timed out waiting for the tunnel to come up")
    }

    /// True when nothing is bound to 127.0.0.1:port. Uses bind(), not connect(),
    /// so it never pokes the remote service with a stray connection.
    private func portIsFree(_ port: Int) -> Bool {
        let s = socket(AF_INET, SOCK_STREAM, 0)
        guard s >= 0 else { return true }
        defer { close(s) }
        var yes: Int32 = 1
        setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(UInt16(truncatingIfNeeded: port)).bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let rc = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return rc == 0
    }

    // MARK: Editing

    func profileNameBinding(_ id: UUID) -> Binding<String> {
        Binding(get: { self.profiles.first { $0.id == id }?.name ?? "" },
                set: { n in if let i = self.profiles.firstIndex(where: { $0.id == id }) { self.profiles[i].name = n } })
    }

    func addProfile() -> UUID {
        let p = Profile(name: "New setup")
        profiles.append(p)
        return p.id
    }

    func duplicateProfile(_ id: UUID) {
        guard let p = profiles.first(where: { $0.id == id }) else { return }
        var copy = Profile(name: p.name + " copy")
        copy.tunnels = p.tunnels.map { var t = $0; t.id = UUID(); return t }
        profiles.append(copy)
    }

    func deleteProfile(_ id: UUID) {
        if let p = profiles.first(where: { $0.id == id }) { stopAll(p) }
        profiles.removeAll { $0.id == id }
    }

    /// Insert or replace. A tunnel that was running is stopped so the new settings can't be silently ignored.
    func upsert(_ t: Tunnel, in profileID: UUID) {
        guard let pi = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        if let ti = profiles[pi].tunnels.firstIndex(where: { $0.id == t.id }) {
            stop(profiles[pi].tunnels[ti])
            profiles[pi].tunnels[ti] = t
        } else {
            profiles[pi].tunnels.append(t)
        }
    }

    func delete(_ t: Tunnel, from profileID: UUID) {
        stop(t)
        guard let pi = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        profiles[pi].tunnels.removeAll { $0.id == t.id }
        states[t.id] = nil
    }

    func move(in profileID: UUID, from: IndexSet, to: Int) {
        guard let pi = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        profiles[pi].tunnels.move(fromOffsets: from, toOffset: to)
    }

    // MARK: Clipboard

    func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
    func copyAllCommands(_ p: Profile) { copy(p.tunnels.map(\.shellCommand).joined(separator: "\n")) }
}
