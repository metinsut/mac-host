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
    #expect(servers[0].pid == 20)
    #expect(servers[0].isReachableFromNetwork)
    #expect(servers[1].addresses == ["127.0.0.1", "[::1]"])
    #expect(!servers[1].isReachableFromNetwork)
    #expect(servers[1].url?.absoluteString == "http://localhost:3000")
}

@Test func readsDockerPortsAndRanges() {
    let ports = ServerScanner.parseDockerPorts(
        "db\t0.0.0.0:1433->1433/tcp, [::]:1433->1433/tcp\nweb\t0.0.0.0:8000-8002->80-82/tcp\nidle\t6379/tcp"
    )
    #expect(ports == [1433: "db", 8000: "web", 8001: "web", 8002: "web"])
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
