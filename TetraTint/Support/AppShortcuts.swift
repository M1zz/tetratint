import AppIntents

// MARK: - 단축어 · Spotlight
//
// 앱을 연 뒤 하는 첫 동작 두 가지를 단축어로 바로 부른다.
// 두 동작 모두 앱 창이 필요하므로 앱을 열고(openAppWhenRun) 그 안에서 실행한다.
// 단축어 · Spotlight 는 Pro 다. 칸이 모자라면 앱은 열고 그 안에서 페이월을 보인다.

/// Pro 가 아니면 페이월을 띄우고 false.
@MainActor
private func shortcutsAllowed() -> Bool {
    guard let lock = PurchaseManager.shared.lock(.shortcuts) else { return true }
    AppState.shared.paywall = lock
    return false
}

/// 화면에서 색을 집어 작업 색으로 — TetraTint 의 가장 흔한 시작.
struct PickColorFromScreenIntent: AppIntent {
    static var title: LocalizedStringResource = "Pick Color from Screen"
    static var description = IntentDescription("Opens TetraTint and starts the eyedropper so you can pick any color on screen.")
    static var openAppWhenRun = true

    @MainActor
    func perform() async throws -> some IntentResult {
        guard shortcutsAllowed() else { return .result() }
        AppState.shared.pickFromScreen(switchToColor: true)
        return .result()
    }
}

/// 사이드바 화면 하나를 곧장 연다.
struct OpenTetraTintSectionIntent: AppIntent {
    static var title: LocalizedStringResource = "Open in TetraTint"
    static var description = IntentDescription("Opens a TetraTint screen: Color, Dynamic Type, System colors, or Palette.")
    static var openAppWhenRun = true

    @Parameter(title: "Screen", description: "The TetraTint screen to open")
    var section: AppSectionEntity

    @MainActor
    func perform() async throws -> some IntentResult {
        guard shortcutsAllowed() else { return .result() }
        AppState.shared.section = section.appSection
        return .result()
    }
}

/// "TetraTint 대비 계산" — 두 색의 hex 글(#1A73E8, 1A73E8, #FFF)을 받아 WCAG 대비를 계산한다.
/// 창이 필요 없어 앱을 앞으로 부르지 않는다. 대비(예: 4.52)를 숫자로 돌려주고, 통과 여부는 말로 알린다.
/// 색은 글로 받는다 — 다른 앱 · 단축어가 만든 hex 를 그대로 넘길 수 있게.
struct ContrastRatioIntent: AppIntent {
    static var title: LocalizedStringResource = "Check Contrast"
    static var description = IntentDescription("Calculates the WCAG contrast ratio between two colors given as hex text, like #1A73E8, and tells you whether text passes.")
    static var openAppWhenRun = false

    @Parameter(title: "Text Color", description: "Hex text, like #1A73E8 or 1A73E8",
               requestValueDialog: "What’s the hex code of the text color?")
    var foreground: String

    @Parameter(title: "Background Color", description: "Hex text, like #FFFFFF or FFF",
               requestValueDialog: "What’s the hex code of the background color?")
    var background: String

    static var parameterSummary: some ParameterSummary {
        Summary("Contrast of \(\.$foreground) on \(\.$background)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Double> & ProvidesDialog {
        guard shortcutsAllowed() else { throw ContrastIntentError.needsPro }
        guard let text = RGB(hex: foreground) else { throw ContrastIntentError.notHex(foreground) }
        guard let back = RGB(hex: background) else { throw ContrastIntentError.notHex(background) }
        let ratio = (WCAG.contrast(text, back) * 100).rounded() / 100
        let shown = ratio.formatted(.number.precision(.fractionLength(2)))
        let dialog: LocalizedStringResource
        switch WCAG.level(ratio) {
        case .aaa: dialog = "\(shown):1 — passes AAA for all text."
        case .aa: dialog = "\(shown):1 — passes AA for body text."
        case .aaLarge: dialog = "\(shown):1 — passes AA for large text only."
        case .fail: dialog = "\(shown):1 — not enough contrast for text."
        }
        return .result(value: ratio, dialog: IntentDialog(dialog))
    }
}

enum ContrastIntentError: Error, CustomLocalizedStringResourceConvertible {
    case needsPro
    case notHex(String)

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .needsPro: "Shortcuts are part of TetraTint Pro. Open TetraTint to see the plans."
        case .notHex(let text): "“\(text)” isn’t a hex color. Try something like #1A73E8."
        }
    }
}

enum AppSectionEntity: String, AppEnum {
    case color, dynamicType, systemColors, palette

    static var typeDisplayRepresentation: TypeDisplayRepresentation = "Screen"
    static var caseDisplayRepresentations: [AppSectionEntity: DisplayRepresentation] = [
        .color: DisplayRepresentation(title: "Color", image: .init(systemName: "paintbrush.pointed.fill")),
        .dynamicType: DisplayRepresentation(title: "Dynamic Type", image: .init(systemName: "textformat.size")),
        .systemColors: DisplayRepresentation(title: "System colors", image: .init(systemName: "paintpalette")),
        .palette: DisplayRepresentation(title: "Palette", image: .init(systemName: "square.grid.2x2")),
    ]

    var appSection: AppSection {
        switch self {
        case .color: return .color
        case .dynamicType: return .dynamicType
        case .systemColors: return .systemColors
        case .palette: return .palette
        }
    }
}

struct TetraTintShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: PickColorFromScreenIntent(),
            phrases: [
                "Pick a color with \(.applicationName)",
                "Pick a color from screen in \(.applicationName)",
            ],
            shortTitle: "Pick Color",
            systemImageName: "eyedropper"
        )
        AppShortcut(
            intent: OpenTetraTintSectionIntent(),
            phrases: [
                "Open \(\.$section) in \(.applicationName)",
                "Show \(.applicationName) \(\.$section)",
            ],
            shortTitle: "Open Screen",
            systemImageName: "sidebar.left"
        )
        AppShortcut(
            intent: ContrastRatioIntent(),
            phrases: [
                "Check contrast in \(.applicationName)",
                "Calculate contrast with \(.applicationName)",
            ],
            shortTitle: "Check Contrast",
            systemImageName: "circle.lefthalf.filled"
        )
    }
}
