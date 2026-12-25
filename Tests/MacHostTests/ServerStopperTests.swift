import Foundation
import Testing
@testable import MacHost

/// Testin kendi açtığı geçici `nc` süreçleriyle gerçek durdurma.
private func startListener(ignoringTerm: Bool) async throws -> (Process, Server) {
    let port = Int.random(in: 40000..<49000)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", "\(ignoringTerm ? "trap '' TERM; " : "")exec /usr/bin/nc -lk 127.0.0.1 \(port)"]
    try process.run()
    for _ in 0..<40 {
        if let server = ServerScanner.listeners().first(where: { $0.pid == process.processIdentifier }) {
            return (process, server)
        }
        try await Task.sleep(for: .milliseconds(100))
    }
    process.terminate()
    throw CancellationError()
}

@Test func stopsServerGracefully() async throws {
    let (process, server) = try await startListener(ignoringTerm: false)
    #expect(await ServerStopper.stop(server))
    process.waitUntilExit()
    #expect(process.terminationStatus == SIGTERM)
}

@Test func forceStopsServerThatIgnoresTerm() async throws {
    let (process, server) = try await startListener(ignoringTerm: true)
    #expect(await ServerStopper.stop(server, patience: 1) == false)
    #expect(process.isRunning)
    #expect(await ServerStopper.stop(server, force: true))
    process.waitUntilExit()
    #expect(process.terminationStatus == SIGKILL)
}

@Test func leavesProcessAloneWhenItNoLongerOwnsThePort() async throws {
    let (process, server) = try await startListener(ignoringTerm: false)
    defer { process.terminate() }
    let stale = Server(port: server.port + 1, pid: server.pid, process: server.process, addresses: server.addresses)
    #expect(await ServerStopper.stop(stale))
    #expect(process.isRunning)
}
