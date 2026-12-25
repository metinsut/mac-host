<p align="center">
  <img src="docs/logo.png" width="112" alt="Mac Host logo">
</p>

<h1 align="center">Mac Host</h1>

<p align="center">
  A macOS menu bar app that shows which servers are running on your Mac, and lets you open or stop them.
</p>

<p align="center"><b>English</b> · <a href="README.tr.md">Türkçe</a></p>

<p align="center">
  <img src="docs/screenshot.png" width="320" alt="Mac Host panel listing five sample servers with their ports">
</p>

## Features

- **Lists listening TCP ports** with a name you recognise: the Docker container, the project folder, or the process name.
- **Shows who can reach each server:** only this Mac (`yalnızca bu Mac`) or the network (`ağa açık`).
- **Opens a server** at `http://localhost:<port>` when you click its row. Right-click to copy the address.
- **Stops a server** from its row, after a confirmation click. If it does not shut down within a few seconds, you can force it.
- **Keeps system noise out of the way:** ports used by macOS services and desktop apps sit in a separate collapsed section and cannot be stopped from the app.
- **Starts at login**, with a checkbox to turn that off.

The list refreshes every 3 seconds while the panel is open; the app does not scan while it is closed. The interface is in Turkish.

## Requirements

- macOS 14 or later
- Xcode 26 or later to build (the app icon uses the Icon Composer format)

## Install

There is no prebuilt download; build it from source:

```bash
git clone https://github.com/metinsut/mac-host.git
cd mac-host
./build.sh install
```

This builds the app, copies it to `/Applications/MacHost.app` (replacing any earlier copy) and starts it. On its first launch from there, it adds itself to your login items.

To build without installing, run `./build.sh`; the app is written to `build/MacHost.app`.

## Uninstall

1. Clear **Açılışta başlat** (start at login) in the panel, then click **Çıkış** (quit).
2. Delete `/Applications/MacHost.app`.

## How stopping works

| Server | Stop (`Durdur`) | Force stop (`Zorla durdur`) |
|---|---|---|
| Process | `SIGTERM` | `SIGKILL` |
| Docker container | `docker stop` | `docker kill` |

- Just before signalling, the app checks that the process still owns the port.
- Stopping a container closes all of its ports.
- Docker commands always go to the engine on this Mac, even if `DOCKER_HOST` or the active Docker context points elsewhere.
- **Durdur** in the right-click menu stops the server without the extra confirmation click.

## Limitations

- Only servers run by your own user are listed. Anything started with `sudo` is not.
- Only TCP is covered, not UDP.
- Container names are available for Docker Desktop and OrbStack.
- A stopped server cannot be restarted from the app.
- The app is signed ad hoc and not notarized, so macOS will warn if you copy the built app to another Mac.

## Privacy

The app has no analytics and sends no data anywhere. It reads the port list with macOS's `lsof` and asks the local Docker engine for container names. It is not sandboxed, because it has to see and stop other processes.

## Development

```bash
swift test
```

| Path | Contents |
|---|---|
| `Sources/MacHost/ServerScanner.swift` | Finds listening ports and names them |
| `Sources/MacHost/ServerStopper.swift` | Stops processes and containers |
| `Sources/MacHost/ServerListView.swift` | The panel |
| `Sources/MacHost/MenuBarIcon.swift` | The menu bar icon |
| `Resources/AppIcon.icon` | App icon source, opens in Icon Composer |
