import Darwin
import Foundation

enum ServerScanner {
    static func scan() async -> [Server] {
        await Task.detached(priority: .userInitiated) { scanNow() }.value
    }

    private static func scanNow() -> [Server] {
        let output = run("/usr/sbin/lsof", ["-nP", "+c0", "-iTCP", "-sTCP:LISTEN", "-Fpcn"])
        var servers = parseLsof(output)

        for index in servers.indices {
            servers[index].executablePath = executablePath(of: servers[index].pid)
            servers[index].workingDirectory = workingDirectory(of: servers[index].pid)
        }

        let usesContainers = servers.contains {
            let path = $0.executablePath ?? ""
            return path.contains("Docker") || path.contains("OrbStack") || path.contains("lima")
        }
        if usesContainers {
            let containers = dockerContainers()
            for index in servers.indices {
                let path = servers[index].executablePath ?? ""
                if path.contains("Docker") || path.contains("OrbStack") || path.contains("lima") {
                    servers[index].container = containers[servers[index].port]
                }
            }
        }
        return servers
    }

    // MARK: - Ayrıştırma

    /// `lsof -Fpcn` çıktısını porta göre sıralı listeye çevirir. Aynı sürecin IPv4/IPv6
    /// kayıtları ve aynı portu paylaşan worker süreçleri tek satırda birleşir.
    static func parseLsof(_ output: String) -> [Server] {
        var pid: Int32 = 0
        var process = ""
        var found: [String: Server] = [:]

        for line in output.split(separator: "\n") {
            let value = String(line.dropFirst())
            switch line.first {
            case "p": pid = Int32(value) ?? 0
            case "c": process = value
            case "n":
                guard let colon = value.lastIndex(of: ":"),
                      let port = Int(value[value.index(after: colon)...])
                else { continue }
                let address = String(value[..<colon])
                let key = "\(process):\(port)"
                if var server = found[key] {
                    if !server.addresses.contains(address) { server.addresses.append(address) }
                    found[key] = server
                } else {
                    found[key] = Server(port: port, pid: pid, process: process, addresses: [address])
                }
            default: continue
            }
        }
        return found.values.sorted { ($0.port, $0.pid) < ($1.port, $1.pid) }
    }

    /// `docker ps` satırlarından ("ad<TAB>0.0.0.0:8000-8002->80-82/tcp, ...") port → konteyner adı.
    static func parseDockerPorts(_ output: String) -> [Int: String] {
        var result: [Int: String] = [:]
        for line in output.split(separator: "\n") {
            let columns = line.split(separator: "\t", maxSplits: 1)
            guard columns.count == 2 else { continue }
            for mapping in columns[1].components(separatedBy: ", ") {
                guard let arrow = mapping.range(of: "->") else { continue }
                let host = mapping[..<arrow.lowerBound]
                guard let colon = host.lastIndex(of: ":") else { continue }
                let bounds = host[host.index(after: colon)...].split(separator: "-").compactMap { Int($0) }
                guard let first = bounds.first, let last = bounds.last, first <= last else { continue }
                for port in first...last { result[port] = String(columns[0]) }
            }
        }
        return result
    }

    // MARK: - Sistem

    private static func dockerContainers() -> [Int: String] {
        let candidates = [
            "/usr/local/bin/docker",
            "/opt/homebrew/bin/docker",
            "/Applications/Docker.app/Contents/Resources/bin/docker",
            NSHomeDirectory() + "/.orbstack/bin/docker",
        ]
        guard let docker = candidates.first(where: FileManager.default.isExecutableFile) else { return [:] }
        return parseDockerPorts(run(docker, ["ps", "--format", "{{.Names}}\t{{.Ports}}"]))
    }

    private static func executablePath(of pid: Int32) -> String? {
        var buffer = [UInt8](repeating: 0, count: 4 * Int(MAXPATHLEN))
        let length = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard length > 0 else { return nil }
        return String(decoding: buffer.prefix(Int(length)), as: UTF8.self)
    }

    private static func workingDirectory(of pid: Int32) -> String? {
        var info = proc_vnodepathinfo()
        let size = Int32(MemoryLayout<proc_vnodepathinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, size) == size else { return nil }
        let path = withUnsafeBytes(of: &info.pvi_cdir.vip_path) {
            String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self)
        }
        return path.isEmpty ? nil : path
    }

    /// Komutu çalıştırıp çıktısını döndürür; yanıt vermeyen komut (ör. takılan Docker) 4 sn sonra kesilir.
    private static func run(_ path: String, _ arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch { return "" }

        let pid = process.processIdentifier
        let timeout = DispatchWorkItem { kill(pid, SIGTERM) }
        DispatchQueue.global().asyncAfter(deadline: .now() + 4, execute: timeout)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        timeout.cancel()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
