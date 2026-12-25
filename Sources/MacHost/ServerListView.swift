import AppKit
import SwiftUI

struct ServerListView: View {
    let store: ServerStore
    let loginItem: LoginItem
    var close: () -> Void = {}

    @State private var showsBackground = false
    @State private var contentHeight: CGFloat = 60

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Sunucular").font(.headline)
                Spacer()
                if store.hasLoaded {
                    Text("\(store.active.count) açık")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            ScrollView {
                list
                    .padding(6)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
            }
            .frame(height: min(contentHeight, 440))

            Divider()

            HStack {
                Button("Yenile") { Task { await store.refresh() } }
                    .keyboardShortcut("r")
                Spacer()
                Toggle("Açılışta başlat", isOn: Binding(
                    get: { loginItem.isEnabled },
                    set: { loginItem.set($0) }
                ))
                .toggleStyle(.checkbox)
                Spacer()
                Button("Çıkış") { NSApp.terminate(nil) }
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
        }
        .frame(width: 320)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            if store.active.isEmpty {
                Text(store.hasLoaded ? "Şu anda açık sunucu yok." : "Taranıyor…")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
            }
            ForEach(store.active) { ServerRow(server: $0, store: store, close: close) }

            if !store.background.isEmpty {
                Button {
                    showsBackground.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.right")
                            .font(.caption2.bold())
                            .rotationEffect(.degrees(showsBackground ? 90 : 0))
                        Text("Sistem ve uygulamalar (\(store.background.count))")
                        Spacer()
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if showsBackground {
                    ForEach(store.background) { ServerRow(server: $0, store: store, close: close) }
                }
            }
        }
    }
}

private struct ServerRow: View {
    let server: Server
    let store: ServerStore
    let close: () -> Void
    @State private var isHovered = false
    @State private var isConfirming = false

    private var stopState: ServerStore.StopState? { store.stopStates[server.id] }

    var body: some View {
        HStack(spacing: 6) {
            Button(action: open) {
                HStack(spacing: 10) {
                    Text(verbatim: "\(server.port)")
                        .font(.body.monospacedDigit().weight(.medium))
                        .frame(width: 50, alignment: .trailing)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(server.title).lineLimit(1).truncationMode(.middle)
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(server.workingDirectory ?? server.executablePath ?? server.process)

            if server.canStop { stopControl }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(.primary.opacity(isHovered ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 6))
        .onHover { hovering in
            isHovered = hovering
            if !hovering { isConfirming = false }
        }
        .contextMenu {
            Button("Tarayıcıda Aç", action: open)
            Button("Adresi Kopyala") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(server.url?.absoluteString ?? "", forType: .string)
            }
            if server.canStop, stopState == nil {
                Divider()
                Button("Durdur") { store.stop(server) }
            }
        }
    }

    @ViewBuilder private var stopControl: some View {
        switch stopState {
        case .stopping:
            ProgressView().controlSize(.small)
        case .stuck:
            Button("Zorla durdur") { store.stop(server, force: true) }
                .controlSize(.small)
                .tint(.red)
        case nil where isConfirming:
            Button("Durdur") {
                isConfirming = false
                store.stop(server)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.red)
        case nil:
            Button { isConfirming = true } label: {
                Image(systemName: "stop.circle")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .opacity(isHovered ? 1 : 0)
            .help("Durdur")
            .accessibilityLabel("\(server.title) sunucusunu durdur")
        }
    }

    private var detail: String {
        switch stopState {
        case .stopping: return "durduruluyor…"
        case .stuck: return "kapanmadı"
        case nil: break
        }
        let scope = server.isReachableFromNetwork ? "ağa açık" : "yalnızca bu Mac"
        let source = server.container != nil ? "Docker" : server.process
        return source == server.title ? scope : "\(source) · \(scope)"
    }

    private func open() {
        guard let url = server.url else { return }
        NSWorkspace.shared.open(url)
        close()
    }
}
