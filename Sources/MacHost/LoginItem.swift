import Foundation
import Observation
import ServiceManagement

/// Uygulamanın oturum açılışında başlatılması (Sistem Ayarları › Genel › Giriş Öğeleri).
@MainActor @Observable
final class LoginItem {
    private(set) var isEnabled = false
    private static let configuredKey = "loginItemConfigured"

    init() { reload() }

    func reload() { isEnabled = SMAppService.mainApp.status == .enabled }

    func set(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Açılışta başlatma ayarlanamadı: %@", error.localizedDescription)
        }
        reload()
        // Kullanıcı Sistem Ayarları'ndan engellediyse izin ekranını göster.
        if enabled, SMAppService.mainApp.status == .requiresApproval {
            SMAppService.openSystemSettingsLoginItems()
        }
    }

    /// Kurulu uygulamanın ilk çalışmasında bir kez açar; sonradan kapatılırsa tekrar açmaz.
    func enableOnFirstLaunch() {
        let defaults = UserDefaults.standard
        guard Bundle.main.bundlePath.hasPrefix("/Applications/"),
              !defaults.bool(forKey: Self.configuredKey)
        else { return }
        set(true)
        if isEnabled { defaults.set(true, forKey: Self.configuredKey) }
    }
}
