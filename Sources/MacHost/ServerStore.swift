import Foundation
import Observation

@MainActor @Observable
final class ServerStore {
    private(set) var servers: [Server] = []
    private(set) var hasLoaded = false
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
    }
}
