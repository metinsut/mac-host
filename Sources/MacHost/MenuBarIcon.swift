import AppKit

/// Logonun menü çubuğu hâli: durum ışıklı üç sunucu ünitesi.
/// Şablon görüntü olduğu için rengi (açık/koyu çubuk, vurgulama) macOS belirler.
/// Ölçüler Retina'da tam piksele oturması için 0,5'in katlarıdır.
enum MenuBarIcon {
    static func make() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 15.5), flipped: true) { _ in
            for y in [0.0, 5.5, 11.0] {
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSColor.black.set()
                NSBezierPath(roundedRect: NSRect(x: 1, y: y, width: 16, height: 4.5), xRadius: 1.5, yRadius: 1.5).fill()

                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(ovalIn: NSRect(x: 3, y: y + 1.25, width: 2, height: 2)).fill()
                NSBezierPath(roundedRect: NSRect(x: 10.5, y: y + 1.75, width: 4, height: 1), xRadius: 0.5, yRadius: 0.5).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Açık sunucular"
        return image
    }
}
