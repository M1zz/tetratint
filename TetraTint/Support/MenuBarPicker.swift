import AppKit

/// 메뉴바 스포이드 — 화면 아무 데나 찍으면 그 색의 값을 메뉴로 바로 보여 준다. 값을 누르면 복사된다.
///
/// 창 대신 `NSMenu` 를 쓴다: 앱을 앞으로 부르지 않아 보고 있던 화면을 가리지 않는다.
@MainActor
final class MenuBarPicker: NSObject, NSMenuDelegate {
    static let shared = MenuBarPicker()
    /// 설정 ▸ 메뉴바에 스포이드 보기.
    static let enabledKey = "tetratint.menuBarPicker"

    private var statusItem: NSStatusItem?
    /// 마지막으로 찍은 색.
    private var picked: RGB?

    func setVisible(_ visible: Bool) {
        if !visible {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
        } else if statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = NSImage(systemSymbolName: "eyedropper",
                                         accessibilityDescription: PlanFeature.menuBarPicker.title)
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            statusItem = item
        }
    }

    /// 열 때마다 마지막 색으로 새로 채운다.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let picked {
            menu.addItem(.sectionHeader(title: String(localized: "Click a value to copy")))
            let name = item(picked.colorName, #selector(copyValue))
            name.image = Self.swatch(picked)
            // macOS 27 은 메뉴 그림을 숨긴다. 이 그림은 찍은 색 자체라 늘 보여야 한다.
            if #available(macOS 27.0, *) { name.preferredImageVisibility = .visible }
            menu.addItem(name)
            for value in [picked.hexString, picked.rgbString, picked.hslString] {
                menu.addItem(item(value, #selector(copyValue)))
            }
            menu.addItem(.separator())
        }
        menu.addItem(item(String(localized: "Pick color from screen"), #selector(pick)))
        if picked != nil {
            menu.addItem(item(String(localized: "Open in TetraTint"), #selector(openInApp)))
        }
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func pick() {
        AppState.shared.sampleScreen { [weak self] hex in
            self?.picked = RGB(hex: hex)
            self?.statusItem?.button?.performClick(nil)
        }
    }

    @objc private func copyValue(_ sender: NSMenuItem) {
        Exporters.copyToClipboard(sender.title)
    }

    @objc private func openInApp() {
        guard let picked else { return }
        AppState.shared.applyBase(picked.hexString)
        AppState.shared.section = .color
        // 창을 닫아 둔 채여도 Dock 아이콘을 누른 것처럼 창이 다시 열린다.
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: .init())
    }

    private static func swatch(_ rgb: RGB) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect.insetBy(dx: 1, dy: 1), xRadius: 4, yRadius: 4)
            NSColor(srgbRed: rgb.r / 255, green: rgb.g / 255, blue: rgb.b / 255, alpha: 1).setFill()
            path.fill()
            NSColor.separatorColor.setStroke()
            path.stroke()
            return true
        }
    }
}
