import Foundation

/// Reads Host aliases out of ~/.ssh/config (following simple Include lines).
enum SSHConfig {
    static func hosts() -> [String] {
        let ssh = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".ssh")
        var seen = Set<String>(), out: [String] = []
        var visited = Set<String>()
        parse(ssh.appendingPathComponent("config").path, sshDir: ssh.path, visited: &visited) { h in
            if seen.insert(h).inserted { out.append(h) }
        }
        return out
    }

    private static func parse(_ path: String, sshDir: String, visited: inout Set<String>, add: (String) -> Void) {
        guard visited.insert(path).inserted,
              let text = try? String(contentsOfFile: path, encoding: .utf8) else { return }
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            let parts = line.split(maxSplits: 1, whereSeparator: { $0 == " " || $0 == "\t" || $0 == "=" })
            guard parts.count == 2 else { continue }
            let key = parts[0].lowercased(), value = String(parts[1]).trimmingCharacters(in: .whitespaces)
            if key == "host" {
                for h in value.split(whereSeparator: { $0 == " " || $0 == "\t" }) {
                    let s = String(h)
                    if !s.contains("*") && !s.contains("?") && !s.hasPrefix("!") { add(s) }
                }
            } else if key == "include" {
                for pattern in value.split(separator: " ") {
                    var p = String(pattern)
                    if p.hasPrefix("~") { p = NSString(string: p).expandingTildeInPath }
                    else if !p.hasPrefix("/") { p = sshDir + "/" + p }
                    var g = glob_t()
                    if glob(p, 0, nil, &g) == 0 {
                        for i in 0..<Int(g.gl_pathc) {
                            if let c = g.gl_pathv[i] {
                                parse(String(cString: c), sshDir: sshDir, visited: &visited, add: add)
                            }
                        }
                    }
                    globfree(&g)
                }
            }
        }
    }
}
