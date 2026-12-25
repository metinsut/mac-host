import Darwin
import Foundation

enum ServerStopper {
    /// Sunucudan düzgünce kapanmasını ister; `force` ile zorla sonlandırır.
    /// Port gerçekten bırakıldıysa `true` döner.
    static func stop(_ server: Server, force: Bool = false, patience: TimeInterval = 5) async -> Bool {
        await Task.detached(priority: .userInitiated) {
            if let container = server.container {
                guard let socket = server.executablePath.flatMap({ ServerScanner.containerSocket(forExecutable: $0) })
                else { return false }
                // `docker stop` kapanması için konteynere kendisi 10 sn tanır.
                _ = ServerScanner.docker([force ? "kill" : "stop", container], socket: socket, timeout: 20)
            } else {
                // Liste birkaç saniyelik olabilir: yalnızca portu hâlâ dinleyen süreçlere sinyal gönder.
                for pid in listeningPids(of: server) { kill(pid, force ? SIGKILL : SIGTERM) }
            }

            let deadline = Date().addingTimeInterval(patience)
            while !listeningPids(of: server).isEmpty {
                if Date() > deadline { return false }
                try? await Task.sleep(for: .milliseconds(250))
            }
            return true
        }.value
    }

    private static func listeningPids(of server: Server) -> [Int32] {
        ServerScanner.listeners()
            .filter { $0.port == server.port && $0.process == server.process }
            .flatMap(\.allPids)
            .filter(server.allPids.contains)
    }
}
