import Foundation

/// Bir TCP portunu dinleyen süreç.
struct Server: Identifiable, Equatable, Sendable {
    let port: Int
    let pid: Int32
    let process: String
    /// Dinlenen adresler: "*", "127.0.0.1", "[::1]" ...
    var addresses: [String]
    var executablePath: String?
    var workingDirectory: String?
    var container: String?
    /// Aynı soketi paylaşan diğer süreçler (ör. nginx worker'ları).
    var workerPids: [Int32] = []

    var id: String { "\(pid):\(port)" }

    var allPids: [Int32] { [pid] + workerPids }

    /// Sistem servisleri, masaüstü uygulamaları ve Docker'ın kendisi buradan durdurulmaz.
    var canStop: Bool {
        container != nil || (!isBackground && !process.hasPrefix("com.docker"))
    }

    /// Önce Docker konteyneri, sonra proje klasörü, yoksa süreç adı.
    var title: String {
        container ?? projectName ?? process
    }

    var projectName: String? {
        guard let workingDirectory,
              workingDirectory != "/",
              workingDirectory != NSHomeDirectory(),
              !workingDirectory.contains("/Library/")
        else { return nil }
        return (workingDirectory as NSString).lastPathComponent
    }

    var isReachableFromNetwork: Bool {
        addresses.contains { !Self.isLoopback($0) }
    }

    var url: URL? {
        let local = addresses.contains { Self.isLoopback($0) || $0 == "*" || $0 == "0.0.0.0" || $0 == "[::]" }
        let host = local ? "localhost" : (addresses.first ?? "localhost")
        return URL(string: "http://\(host):\(port)")
    }

    /// macOS servisleri ve masaüstü uygulamalarının kendi iç portları.
    var isBackground: Bool {
        if container != nil || process.hasPrefix("com.docker") { return false }
        guard let path = executablePath else { return false }
        if ["/System/", "/usr/libexec/", "/usr/sbin/"].contains(where: path.hasPrefix) { return true }
        // Homebrew ve python.org Python'u da bir .app paketinin içinden çalışır.
        if path.contains("/Python.app/") { return false }
        return path.contains(".app/Contents/MacOS/") || path.contains(".app/Contents/Frameworks/")
    }

    private static func isLoopback(_ address: String) -> Bool {
        address.hasPrefix("127.") || address == "[::1]"
    }
}
