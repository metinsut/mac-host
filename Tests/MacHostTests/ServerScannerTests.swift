import Testing
@testable import MacHost

@Test func mergesAddressesAndWorkers() {
    let output = """
    p10
    cnode
    f1
    n127.0.0.1:3000
    f2
    n[::1]:3000
    p20
    cnginx
    f3
    n*:80
    p21
    cnginx
    f3
    n*:80
    """
    let servers = ServerScanner.parseLsof(output)
    #expect(servers.map(\.port) == [80, 3000])
    #expect(servers[0].allPids == [20, 21])
    #expect(servers[0].isReachableFromNetwork)
    #expect(servers[1].addresses == ["127.0.0.1", "[::1]"])
    #expect(!servers[1].isReachableFromNetwork)
    #expect(servers[1].url?.absoluteString == "http://localhost:3000")
}

@Test func keepsDifferentServersOnSamePortApart() {
    let servers = ServerScanner.parseLsof("p10\ncnode\nn127.0.0.1:3000\np11\ncnode\nn[::1]:3000")
    #expect(servers.map(\.allPids) == [[10], [11]])
}

/// kill(0, …) tüm süreç grubunu sonlandırır; geçersiz PID asla listeye girmemeli.
@Test func ignoresInvalidPids() {
    #expect(ServerScanner.parseLsof("pabc\ncnode\nn*:3000\np0\ncnode\nn*:3001\np-1\ncnode\nn*:3002").isEmpty)
}

@Test func onlyLocalContainerEnginesGetASocket() {
    func socket(_ path: String) -> String? { ServerScanner.containerSocket(forExecutable: path, home: "/h") }
    #expect(socket("/Applications/Docker.app/Contents/MacOS/com.docker.backend") == "/h/.docker/run/docker.sock")
    #expect(socket("/Users/a/Docker/climate/server") == nil)
}

@Test func readsDockerPortsAndRanges() {
    let ports = ServerScanner.parseDockerPorts(
        "db\t0.0.0.0:1433->1433/tcp, [::]:1433->1433/tcp\nweb\t0.0.0.0:8000-8002->80-82/tcp\nidle\t6379/tcp"
    )
    #expect(ports == [1433: "db", 8000: "web", 8001: "web", 8002: "web"])
}

@Test func onlyServersCanBeStopped() {
    var docker = Server(port: 1, pid: 1, process: "com.docker.backend", addresses: ["*"])
    #expect(!docker.canStop)
    docker.container = "db"
    #expect(docker.canStop)
    let app = "/Applications/GitKraken.app/Contents/MacOS/GitKraken"
    #expect(!Server(port: 1, pid: 1, process: "x", addresses: ["*"], executablePath: app).canStop)
}

@Test func separatesDesktopAppsFromServers() {
    func isBackground(_ path: String) -> Bool {
        Server(port: 1, pid: 1, process: "x", addresses: ["*"], executablePath: path).isBackground
    }
    #expect(isBackground("/System/Library/CoreServices/ControlCenter.app/Contents/MacOS/ControlCenter"))
    #expect(isBackground("/Applications/GitKraken.app/Contents/MacOS/GitKraken"))
    #expect(!isBackground("/opt/homebrew/bin/node"))
    #expect(!isBackground("/Applications/Postgres.app/Contents/Versions/16/bin/postgres"))
    #expect(!isBackground("/opt/homebrew/Frameworks/Python.framework/Resources/Python.app/Contents/MacOS/Python"))
}
