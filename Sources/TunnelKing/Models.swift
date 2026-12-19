import Foundation

enum TunnelKind: String, Codable, CaseIterable, Identifiable {
    case local   // ssh -L  localPort -> remoteHost:remotePort
    case socks   // ssh -D  SOCKS proxy on localPort
    var id: String { rawValue }
    var label: String { self == .local ? "Port forward (-L)" : "SOCKS proxy (-D)" }
}

struct Tunnel: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var host: String            // alias from ~/.ssh/config
    var localPort: Int
    var remoteHost: String = "localhost"
    var remotePort: Int
    var kind: TunnelKind = .local

    init(id: UUID = UUID(), name: String, host: String, localPort: Int,
         remoteHost: String = "localhost", remotePort: Int, kind: TunnelKind = .local) {
        self.id = id; self.name = name; self.host = host; self.localPort = localPort
        self.remoteHost = remoteHost; self.remotePort = remotePort; self.kind = kind
    }

    // Tolerant decoding so hand-edited config files can omit optional keys.
    enum CodingKeys: String, CodingKey { case id, name, host, localPort, remoteHost, remotePort, kind }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        host = try c.decode(String.self, forKey: .host)
        localPort = try c.decode(Int.self, forKey: .localPort)
        remoteHost = try c.decodeIfPresent(String.self, forKey: .remoteHost) ?? "localhost"
        remotePort = try c.decodeIfPresent(Int.self, forKey: .remotePort) ?? localPort
        kind = try c.decodeIfPresent(TunnelKind.self, forKey: .kind) ?? .local
    }

    var displayName: String { name.isEmpty ? "\(host):\(remotePort)" : name }

    var summary: String {
        switch kind {
        case .local: return "localhost:\(localPort)  →  \(host) → \(remoteHost):\(remotePort)"
        case .socks: return "SOCKS proxy on localhost:\(localPort)  via  \(host)"
        }
    }

    private var forwardSpec: [String] {
        switch kind {
        case .local: return ["-L", "\(localPort):\(remoteHost):\(remotePort)"]
        case .socks: return ["-D", "\(localPort)"]
        }
    }

    /// Arguments the app uses when it launches ssh itself.
    var sshArguments: [String] {
        ["-N",
         "-o", "ExitOnForwardFailure=yes",
         "-o", "BatchMode=yes",
         "-o", "ConnectTimeout=10",
         "-o", "ServerAliveInterval=30",
         "-o", "ServerAliveCountMax=3"] + forwardSpec + [host]
    }

    /// Command for pasting into a terminal.
    var shellCommand: String {
        (["ssh", "-N", "-o", "ExitOnForwardFailure=yes"] + forwardSpec + [host]).joined(separator: " ")
    }
}

struct Profile: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var tunnels: [Tunnel] = []

    init(id: UUID = UUID(), name: String, tunnels: [Tunnel] = []) {
        self.id = id; self.name = name; self.tunnels = tunnels
    }
    enum CodingKeys: String, CodingKey { case id, name, tunnels }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        name = try c.decode(String.self, forKey: .name)
        tunnels = try c.decodeIfPresent([Tunnel].self, forKey: .tunnels) ?? []
    }
}

struct Config: Codable {
    var profiles: [Profile]
}

enum TunnelState: Equatable {
    case stopped, connecting, running
    case failed(String)
    var isActive: Bool { self == .connecting || self == .running }
}
