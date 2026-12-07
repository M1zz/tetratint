import SwiftUI
import AppKit
import LeeoKit

enum OnboardingState {
    /// 첫 실행 안내를 본 적이 있는가. 도움말 메뉴 ▸ Welcome to TetraTint 가 false 로 되돌려 다시 띄운다.
    static let storageKey = "hasSeenOnboarding"

    /// 스크린샷 · 시험처럼 사람이 아닌 실행에는 안내를 띄우지 않는다.
    static var isAutomatedLaunch: Bool {
        let info = ProcessInfo.processInfo
        return info.arguments.contains("-screenshotUnlocked")
            || info.arguments.contains("-skipOnboarding")
            || info.environment["XCTestConfigurationFilePath"] != nil
    }
}

/// 첫 실행 안내 — 앱의 일을 한 번 직접 해 본다.
/// 색을 고르고(작업 색이 된다) → 세 모드로 바뀌는 모습을 보고 → 코드를 복사하고 팔레트에 담는다.
/// `onFinish(skipped)` — 끝까지 갔으면 false, 건너뛰었으면 true.
struct TetraTintOnboardingView: View {
    let onFinish: (_ skipped: Bool) -> Void

    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var store: PaletteStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let purchases = PurchaseManager.shared

    @State private var step = 0
    @State private var lens: Appearance = .dark
    @State private var copied = false

    private let stepCount = 3

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Step \(step + 1) of \(stepCount)")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding([.horizontal, .top], 32)

            ScrollView {
                Group {
                    switch step {
                    case 0: pickStep
                    case 1: lensStep
                    default: codeStep
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
                .id(step)
                .transition(reduceMotion ? .opacity : .push(from: .trailing))
            }

            Divider()
            footer
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
        }
        .frame(width: 580, height: 540)
    }

    // MARK: 1. 색 고르기

    private var pickStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("Pick a color for your app",
                    detail: "Choose one below, or open the color picker for your own brand color.")

            HStack(spacing: 18) {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color(hex: appState.set.light))
                    .frame(width: 96, height: 96)
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.primary.opacity(0.12)))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: appState.set.light.colorName)
                        .font(.title2.weight(.semibold))
                    Text(verbatim: appState.set.light)
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .keepsLeftToRight()
                }
                .accessibilityElement(children: .combine)
            }

            HStack(spacing: 10) {
                ForEach(SystemColorData.tints.prefix(8)) { entry in
                    let hex = entry.set.light
                    let selected = appState.set.light == hex
                    Button { appState.applyBase(hex) } label: {
                        Circle()
                            .fill(Color(hex: hex))
                            .frame(width: 30, height: 30)
                            .overlay(Circle().strokeBorder(.primary, lineWidth: selected ? 3 : 0).padding(-4))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: hex.colorName))
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }

                ColorPicker(
                    "Your own color",
                    selection: Binding(
                        get: { Color(hex: appState.set.light) },
                        set: { if let hex = NSColor($0).hexString { appState.applyBase(hex) } }
                    ),
                    supportsOpacity: false
                )
                .padding(.leading, 8)
            }
        }
    }

    // MARK: 2. 세 모드로 보기

    private var lensStep: some View {
        VStack(alignment: .leading, spacing: 20) {
            heading("See it in every mode",
                    detail: "TetraTint made a dark and a high-contrast version of your color. Switch between them.")

            Picker("Mode", selection: $lens) {
                ForEach([Appearance.dark, .lightHighContrast, .darkHighContrast]) { mode in
                    Text(mode.shortLabel).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            HStack(spacing: 14) {
                sample(.light, title: Text("Your color"))
                Image(systemName: "arrow.forward")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .flipsForRightToLeftLayoutDirection(true)
                    .accessibilityHidden(true)
                sample(lens, title: Text(lens.displayName))
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: lens)

            Text(lens.roleDescription)
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    /// 한 모드의 색을 그 모드의 배경 위에 — 단추 하나와 대비 숫자.
    private func sample(_ mode: Appearance, title: Text) -> some View {
        let hex = appState.set[mode]
        let ratio = WCAG.contrast(hex: hex, hex: mode.backgroundHex)
        let label: Color = WCAG.contrast(hex: hex, hex: "#FFFFFF") >= 3 ? .white : .black
        return VStack(alignment: .leading, spacing: 10) {
            title
                .font(.callout.weight(.semibold))
                .foregroundStyle(mode.isDark ? .white : .black)
            Text("Button")
                .fontWeight(.medium)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(Color(hex: hex), in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(label)
            HStack {
                Text(verbatim: hex).keepsLeftToRight()
                Spacer()
                Text(verbatim: String(format: "%.1f:1", ratio)).keepsLeftToRight()
            }
            .font(.system(.callout, design: .monospaced))
            .foregroundStyle(mode.isDark ? .white.opacity(0.7) : .black.opacity(0.6))
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(Color(hex: mode.backgroundHex), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.12)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(Text(verbatim: "\(hex.colorName), \(hex), \(String(format: "%.1f:1", ratio))"))
    }

    // MARK: 3. 코드로 가져가기

    private var codeStep: some View {
        VStack(alignment: .leading, spacing: 16) {
            heading("Take it to your code",
                    detail: "Copy the code and paste it into your Xcode project. Every mode switches on its own.")

            TextField("Color name", text: $appState.colorName)
                .textFieldStyle(.roundedBorder)
                .frame(width: 220)

            ScrollView([.horizontal, .vertical]) {
                Text(verbatim: code)
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 170)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.primary.opacity(0.12)))
            .environment(\.layoutDirection, .leftToRight)

            Button {
                Exporters.copyToClipboard(code)
                LeeoAnalyticsCenter.track(.custom(name: "color_exported", parameters: [:]))
                copied = true
            } label: {
                Label(copied ? "Copied" : "Copy code", systemImage: copied ? "checkmark" : "doc.on.doc")
            }
            .controlSize(.large)
        }
    }

    private var code: String {
        Exporters.swiftUIProgrammaticCode(name: appState.colorName, set: appState.set)
    }

    // MARK: 공통

    private func heading(_ title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.largeTitle.weight(.bold))
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(.title3)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var isLast: Bool { step == stepCount - 1 }

    private var footer: some View {
        HStack {
            if isLast {
                Button("Later") { onFinish(false) }
                    .keyboardShortcut(.cancelAction)
            } else {
                Button("Skip") { onFinish(true) }
                    .keyboardShortcut(.cancelAction)
            }
            Spacer()
            if step > 0 {
                Button("Back") { go(step - 1) }
            }
            if isLast {
                Button("Save to palette and start") { saveAndFinish() }
                    .keyboardShortcut(.defaultAction)
            } else {
                Button("Next") { go(step + 1) }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .controlSize(.large)
    }

    private func go(_ next: Int) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { step = next }
    }

    /// 고른 색이 팔레트의 첫 색이 된다. 팔레트가 꽉 찬 사람이 다시 열었다면 담지 않고 닫는다.
    private func saveAndFinish() {
        if purchases.paletteLock(existing: store.items.count) == nil {
            store.add(name: appState.colorName, set: appState.set)
        }
        onFinish(false)
    }
}
