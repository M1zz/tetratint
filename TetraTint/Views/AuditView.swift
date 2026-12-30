import SwiftUI
import LeeoKit

/// Paste every color already used in an app and get a triage verdict:
/// which colors are fine as-is, which need a High Contrast variant to
/// pass the Accessibility Nutrition Label's Sufficient Contrast bar,
/// and which should not carry text at all.
/// "Contrast" lens: the working color's WCAG verdict, plus a bulk tool to
/// audit a whole pasted palette.
struct ContrastLens: View {
    @EnvironmentObject private var store: PaletteStore
    @EnvironmentObject private var appState: AppState

    @State private var input: String = "#007AFF\n#8E8E93\n#FFCC00\n#34C759"
    @State private var results: [AuditResult] = []
    /// 작업 색을 맞대어 볼 배경색. 마지막으로 고른 색을 기억한다.
    @AppStorage("tetratint.contrast.background") private var background = "#F2F2F7"
    @State private var backgroundField = ""
    /// 배경색 칸에 색으로 읽히지 않는 글자를 넣고 엔터를 친 횟수 (칸을 흔든다).
    @State private var backgroundRejects = 0
    private let purchases = PurchaseManager.shared

    struct AuditResult: Identifiable {
        let id = UUID()
        let hex: String
        let contrastOnWhite: Double
        let contrastOnBlack: Double

        enum Verdict {
            case passes            // 4.5:1 on its background already
            case needsHCVariant    // 3.0–4.5, fine for UI but text needs an HC variant
            case decorativeOnly    // below 3.0, avoid for text and key UI

            init(ratio: Double) {
                switch WCAG.level(ratio) {
                case .aaa, .aa: self = .passes
                case .aaLarge: self = .needsHCVariant
                case .fail: self = .decorativeOnly
                }
            }

            var label: String {
                switch self {
                case .passes: return String(localized: "Use as is")
                case .needsHCVariant: return String(localized: "Needs high contrast")
                case .decorativeOnly: return String(localized: "Decorative only")
                }
            }

            var detail: String {
                switch self {
                case .passes: return String(localized: "Meets 4.5:1 for text")
                case .needsHCVariant: return String(localized: "Passes 3:1 for UI; text or High Contrast needs a variant")
                case .decorativeOnly: return String(localized: "Below 3:1; do not use for text, icons, or status")
                }
            }

            var color: Color {
                switch self {
                case .passes: return .green
                case .needsHCVariant: return .orange
                case .decorativeOnly: return .red
                }
            }

            var icon: String {
                switch self {
                case .passes: return "checkmark.circle.fill"
                case .needsHCVariant: return "wand.and.stars"
                case .decorativeOnly: return "nosign"
                }
            }
        }

        var lightVerdict: Verdict { Verdict(ratio: contrastOnWhite) }
        var darkVerdict: Verdict { Verdict(ratio: contrastOnBlack) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            workingColorSection
            pairSection
            Divider()
            inputSection
            if !results.isEmpty {
                resultsSection
            }
        }
    }

    // MARK: Working color

    /// The shared working color, audited live so this screen is a lens on it.
    private var workingColorSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Working color")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            row(auditResult(for: appState.set.light))
        }
    }

    // MARK: Two colors

    /// 작업 색을 글자로, 고른 색을 배경으로 맞대어 본다 (Pro).
    private var pairSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Contrast between any two colors")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if let lock = purchases.lock(.contrastPair) {
                Button { appState.paywall = lock } label: {
                    Label("Background Color", systemImage: "lock")
                }
            } else {
                pairRow
            }
        }
    }

    private var pairRow: some View {
        let ratio = WCAG.contrast(hex: appState.set.light, hex: background)
        return HStack(spacing: 14) {
            Text(verbatim: "Aa")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(Color(hex: appState.set.light))
                .frame(width: 88, height: 64)
                .background(Color(hex: background), in: RoundedRectangle(cornerRadius: 6))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                backgroundControls
                verdictCell(title: appState.set.light, ratio: ratio, verdict: .init(ratio: ratio))
                if WCAG.level(ratio) == .aaLarge || WCAG.level(ratio) == .fail { closestPassingButton(target: 4.5) }
                olderEyesCell(ratio)
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    /// 시니어 기준 7:1. 못 미치면 그 기준을 통과하는 가까운 색을 권한다.
    @ViewBuilder
    private func olderEyesCell(_ ratio: Double) -> some View {
        let easy = WCAG.level(ratio) == .aaa
        Label {
            Text(easy ? "Easy for older eyes too (7:1)" : "Hard for older eyes. Aim for 7:1.")
        } icon: {
            Image(systemName: easy ? "checkmark.circle.fill" : "eyeglasses")
                .foregroundStyle(easy ? .green : .orange)
        }
        .font(.body)
        if !easy { closestPassingButton(target: WCAG.olderEyesTarget) }
    }

    /// 기준에 못 미치면, 가장 가까운 통과 색으로 바로 바꾼다. 어떤 밝기로도 안 되는 배경이면 단추가 없다.
    @ViewBuilder
    private func closestPassingButton(target: Double) -> some View {
        if let text = RGB(hex: appState.set.light), let back = RGB(hex: background),
           let fixed = WCAG.closestPassing(text, on: back, target: target)?.hexString {
            Button { appState.applyBase(fixed) } label: {
                Label {
                    Text("Use closest passing color: \(fixed)")
                } icon: {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color(hex: fixed))
                        .frame(width: 16, height: 16)
                }
            }
        }
    }

    private var backgroundControls: some View {
        HStack(spacing: 8) {
            Text("Background Color")
            ColorPicker(
                "Background Color",
                selection: Binding(
                    get: { Color(hex: background) },
                    set: { if let hex = NSColor($0).hexString { background = hex } }
                ),
                supportsOpacity: false
            )
            .labelsHidden()
            .accessibilityValue(Text(verbatim: "\(background.colorName), \(background)"))

            TextField("#FFFFFF", text: $backgroundField)
                .accessibilityLabel(Text("Background Color"))
                .textFieldStyle(.roundedBorder)
                .font(.system(.title3, design: .monospaced))
                .keepsLeftToRight()
                .frame(width: 120)
                .onChange(of: backgroundField) { _, typed in
                    if let hex = RGB(hex: typed)?.hexString { background = hex }
                }
                .onSubmit {
                    // 색으로 읽히지 않는 글자를 되돌릴 때는 칸을 살짝 흔들어 알린다.
                    if RGB(hex: backgroundField) == nil { backgroundRejects += 1 }
                    backgroundField = background
                }
                .leeoShake(trigger: backgroundRejects)
                // 색 우물 · 스포이드로 바뀐 색만 칸에 옮긴다. 치는 중인 글자("FFF")는 건드리지 않는다.
                .onChange(of: background, initial: true) { _, hex in
                    if RGB(hex: backgroundField)?.hexString != hex { backgroundField = hex }
                }

            Button {
                appState.sampleScreen { hex in
                    background = hex
                    NSApp.activate(ignoringOtherApps: true)
                }
            } label: {
                Label("Pick color from screen", systemImage: "eyedropper")
                    .labelStyle(.iconOnly)
            }
            .help("Pick color from screen")
        }
    }

    private func auditResult(for hex: String) -> AuditResult {
        let normalized = RGB(hex: hex)?.hexString ?? hex
        return AuditResult(
            hex: normalized,
            contrastOnWhite: WCAG.contrast(hex: normalized, hex: "#FFFFFF"),
            contrastOnBlack: WCAG.contrast(hex: normalized, hex: "#000000")
        )
    }

    // MARK: Input

    private var inputSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Paste the colors your app uses (separated by line breaks or commas)")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)

            TextEditor(text: $input)
                .font(.system(.title3, design: .monospaced))
                .keepsLeftToRight()
                .frame(height: 110)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                )

            livePreview

            HStack {
                // 색 하나는 무료, 두 색 이상을 한 번에 판정하는 것은 Plus.
                let lock = parsedSwatches.filter(\.valid).count > 1 ? purchases.lock(.bulkAudit) : nil
                Button {
                    if let lock { appState.paywall = lock } else { runAudit() }
                } label: {
                    Label("Audit", systemImage: lock == nil ? "checklist" : "lock")
                }
                .keyboardShortcut(.return, modifiers: [.command])

                if !store.items.isEmpty {
                    Button("Use palette colors") {
                        input = store.items.map(\.set.light).joined(separator: "\n")
                    }
                }

                Text("Screens each color against light (vs white) and dark (vs black) backgrounds using WCAG thresholds.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Live preview — shows each pasted color instantly, before auditing

    private struct ParsedSwatch: Identifiable {
        let id = UUID()
        let token: String
        let hex: String?      // nil when the token isn't a valid color
        var valid: Bool { hex != nil }
    }

    private var parsedSwatches: [ParsedSwatch] {
        input
            .components(separatedBy: CharacterSet(charactersIn: "\n,; \t"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { token in
                ParsedSwatch(token: token, hex: RGB(hex: token)?.hexString)
            }
    }

    @ViewBuilder
    private var livePreview: some View {
        let swatches = parsedSwatches
        if !swatches.isEmpty {
            let invalid = swatches.filter { !$0.valid }.count
            VStack(alignment: .leading, spacing: 6) {
                Text(invalid == 0
                     ? "Preview: \(swatches.count) colors"
                     : "Preview: \(swatches.count) colors, \(invalid) unrecognized")
                    .font(.callout)
                    .leeoRolling([swatches.count, invalid])
                    .foregroundStyle(.secondary)

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 108), spacing: 8)],
                    alignment: .leading,
                    spacing: 8
                ) {
                    ForEach(swatches) { swatchChip($0) }
                }
            }
        }
    }

    private func swatchChip(_ s: ParsedSwatch) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4)
                .fill(s.valid ? Color(hex: s.hex!) : Color.gray.opacity(0.15))
                .frame(width: 24, height: 24)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                )
                .overlay {
                    if !s.valid {
                        Image(systemName: "questionmark")
                            .font(.callout.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }

            Text(s.valid ? s.hex! : s.token)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(s.valid ? .primary : .secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 6))
        .help(Text(verbatim: s.hex?.colorName ?? s.token))
        // 알아본 색은 이름과 hex 를, 못 알아본 글자는 그대로 읽는다.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: s.hex.map { "\($0.colorName), \($0)" } ?? s.token))
    }

    private func runAudit() {
        let tokens = input
            .components(separatedBy: CharacterSet(charactersIn: "\n,; \t"))
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        results = tokens.compactMap { token in
            guard let rgb = RGB(hex: token) else { return nil }
            let hex = rgb.hexString
            return AuditResult(
                hex: hex,
                contrastOnWhite: WCAG.contrast(hex: hex, hex: "#FFFFFF"),
                contrastOnBlack: WCAG.contrast(hex: hex, hex: "#000000")
            )
        }
    }

    // MARK: Results

    private var resultsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            let needsWork = results.filter {
                $0.lightVerdict != .passes || $0.darkVerdict != .passes
            }.count
            HStack {
                Text("\(needsWork) of \(results.count) colors need a high-contrast variant")
                    .font(.title3.weight(.semibold))
                    .leeoRolling([needsWork, results.count])
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                let lock = purchases.lock(.contrastReport)
                Button {
                    if let lock {
                        appState.paywall = lock
                    } else if ContrastReport.save(hexes: results.map(\.hex), background: background) {
                        LeeoEngagement.shared.registerSignificantEvent()
                    }
                } label: {
                    Label("Save report", systemImage: lock == nil ? "doc.richtext" : "lock")
                }
            }

            ForEach(results) { result in
                row(result)
            }
        }
    }

    private func row(_ result: AuditResult) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(hex: result.hex))
                    .frame(width: 56, height: 40)
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                    )

                Text(result.hex)
                    .font(.system(.callout, design: .monospaced))
            }
            .frame(width: 88)
            .swatchAccessibility(
                role: String(localized: "Color"),
                hex: result.hex,
                note: "\(result.lightVerdict.label), \(result.darkVerdict.label)"
            )

            VStack(alignment: .leading, spacing: 8) {
                verdictCell(
                    title: String(localized: "Light"),
                    ratio: result.contrastOnWhite,
                    verdict: result.lightVerdict
                )

                verdictCell(
                    title: String(localized: "Dark"),
                    ratio: result.contrastOnBlack,
                    verdict: result.darkVerdict
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if result.lightVerdict != .passes || result.darkVerdict != .passes {
                FlyingAddButton(color: Color(hex: result.hex),
                                lock: purchases.paletteLock(existing: store.items.count)) {
                    store.add(
                        name: "audited\(result.hex.dropFirst())",
                        set: VariantDeriver.derive(fromLight: result.hex)
                    )
                } label: {
                    Label("Derive four variants", systemImage: "wand.and.stars")
                }
                .help("Derive four variants including high contrast and save to the palette")
                .fixedSize()
            }
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private func verdictCell(title: String, ratio: Double, verdict: AuditResult.Verdict) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: verdict.icon)
                .foregroundStyle(verdict.color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: "\(title)  \(String(format: "%.2f", ratio)):1  \(verdict.label)")
                    .font(.callout.weight(.medium))
                    .leeoRolling(ratio)
                Text(verdict.detail)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
