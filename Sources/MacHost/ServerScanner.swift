import Darwin
import Foundation

enum ServerScanner {
    static func scan() async -> [Server] {
        await Task.detached(priority: .userInitiated) { scanNow() }.value
    }

    private static func scanNow() -> [Server] {
        var servers = listeners()

        for index in servers.indices {
            servers[index].executablePath = executablePath(of: servers[index].pid)
            servers[index].workingDirectory = workingDirectory(of: servers[index].pid)
        }

        let sockets = servers.map { $0.executablePath.flatMap { containerSocket(forExecutable: $0) } }
        for socket in Set(sockets.compactMap { $0 }) {
            let containers = parseDockerPorts(docker(["ps", "--format", "{{.Names}}\t{{.Ports}}"], socket: socket))
            for index in servers.indices where sockets[index] == socket {
                servers[index].container = containers[servers[index].port]
            }
        }
        return servers
    }

    /// Yalnızca dinleyen süreçler; yol, klasör ve konteyner bilgisi olmadan.
    static func listeners() -> [Server] {
        parseLsof(run("/usr/sbin/lsof", ["-nP", "+c0", "-iTCP", "-sTCP:LISTEN", "-Fpcn"]))
    }

    // MARK: - Ayrıştırma

    /// `lsof -Fpcn` çıktısını porta göre sıralı listeye çevirir. Bir sürecin IPv4/IPv6 kayıtları
    /// ve aynı adresi paylaşan worker süreçleri tek satırda birleşir. Aynı portu farklı
    /// adreslerde dinleyen süreçler ayrı sunuculardır, birleşmez.
    static func parseLsof(_ output: String) -> [Server] {
        var pid: Int32 = 0
        var process = ""
        var byProcess: [String: Server] = [:]

        for line in output.split(separator: "\n") {
            let value = String(line.dropFirst())
            switch line.first {
            case "p": pid = Int32(value) ?? 0 // 0 geçersizdir; aşağıda atlanır
            case "c": process = value
            case "n":
                guard pid > 0,
                      let colon = value.lastIndex(of: ":"),
                      let port = Int(value[value.index(after: colon)...])
                else { continue }
                let address = String(value[..<colon])
                var server = byProcess["\(pid):\(port)"]
                    ?? Server(port: port, pid: pid, process: process, addresses: [])
                if !server.addresses.contains(address) { server.addresses.append(address) }
                byProcess[server.id] = server
            default: continue
            }
        }

        var merged: [String: Server] = [:]
        for server in byProcess.values.sorted(by: { $0.pid < $1.pid }) {
            let key = "\(server.process):\(server.port):\(server.addresses.sorted())"
            if merged[key] == nil {
                merged[key] = server
            } else {
                merged[key]?.workerPids.append(server.pid)
            }
        }
        return merged.values.sorted { ($0.port, $0.pid) < ($1.port, $1.pid) }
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

    /// Portu yayınlayan süreç yerel bir konteyner motoruna aitse onun soketi.
    static func containerSocket(forExecutable path: String, home: String = NSHomeDirectory()) -> String? {
        if path.contains("/Docker.app/Contents/") { return home + "/.docker/run/docker.sock" }
        if path.contains("/OrbStack.app/Contents/") { return home + "/.orbstack/run/docker.sock" }
        return nil
    }

    /// Her zaman verilen yerel sokete bağlanır. Aksi hâlde DOCKER_HOST veya seçili docker context'i
    /// uzak bir makineyi gösteriyorsa oradaki konteynerler listelenir, hatta durdurulurdu.
    static func docker(_ arguments: [String], socket: String, timeout: TimeInterval = 4) -> String {
        let candidates = [
            "/usr/local/bin/docker",
            "/opt/homebrew/bin/docker",
            "/Applications/Docker.app/Contents/Resources/bin/docker",
            NSHomeDirectory() + "/.orbstack/bin/docker",
        ]
        guard let docker = candidates.first(where: FileManager.default.isExecutableFile) else { return "" }
        return run(docker, ["--host", "unix://" + socket] + arguments, timeout: timeout)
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

    /// Komutu çalıştırıp çıktısını döndürür; yanıt vermeyen komut (ör. takılan Docker) süre dolunca kesilir.
    private static func run(_ path: String, _ arguments: [String], timeout: TimeInterval = 4) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch { return "" }

        // Ham PID'ye sinyal göndermek yerine: süreç bitmişse terminate() hiçbir şey yapmaz.
        let expiry = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: expiry)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        expiry.cancel()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
