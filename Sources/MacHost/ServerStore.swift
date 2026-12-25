import Foundation
import Observation

@MainActor @Observable
final class ServerStore {
    enum StopState { case stopping, stuck }

    private(set) var servers: [Server] = []
    private(set) var hasLoaded = false
    private(set) var stopStates: [Server.ID: StopState] = [:]
    private var polling: Task<Void, Never>?

    var active: [Server] { servers.filter { !$0.isBackground } }
    var background: [Server] { servers.filter(\.isBackground) }

    /// Panel açıkken listeyi 3 saniyede bir tazeler.
    func startPolling() {
        polling?.cancel()
        polling = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }

    func stopPolling() {
        polling?.cancel()
        polling = nil
    }

    func refresh() async {
        let latest = await ServerScanner.scan()
        guard !Task.isCancelled else { return }
        if latest != servers { servers = latest }
        hasLoaded = true
        let ids = Set(latest.map(\.id))
        stopStates = stopStates.filter { $0.value == .stopping || ids.contains($0.key) }
    }

    /// Panel kapansa da sürer. Sunucu kapanmazsa satır "zorla durdur" seçeneğini gösterir.
    func stop(_ server: Server, force: Bool = false) {
        guard server.canStop, stopStates[server.id] != .stopping else { return }
        stopStates[server.id] = .stopping
        Task {
            let stopped = await ServerStopper.stop(server, force: force)
            stopStates[server.id] = stopped ? nil : .stuck
            await refresh()
        }
    }
}
