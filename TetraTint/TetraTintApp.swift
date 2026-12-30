import SwiftUI
import AppKit
import TipKit
import LeeoKit

// MARK: - Navigation sections

enum AppSection: String, CaseIterable, Identifiable {
    case color = "Color"
    case dynamicType = "Dynamic Type"
    case systemColors = "System colors"
    case palette = "Palette"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .color: return "paintbrush.pointed.fill"
        case .dynamicType: return "textformat.size"
        case .systemColors: return "paintpalette"
        case .palette: return "square.grid.2x2"
        }
    }
}

// MARK: - Shared working color

/// Single source of truth for the color the whole app is examining.
/// Every lens (Generator, Color vision, …) reads and edits the same color,
/// so picking or tweaking it in one place updates all the others.
@MainActor
final class AppState: ObservableObject {
    /// The one instance the window shows. Shortcuts (App Intents) act on it too.
    static let shared = AppState()

    @Published var section: AppSection = .color
    @Published var set: AppearanceSet = VariantDeriver.derive(fromLight: "#007AFF")
    @Published var baseHex: String = "#007AFF"
    /// Export/asset name for the working color.
    @Published var colorName: String = "brandPrimary"
    /// True once any variant was hand-edited away from the derived value.
    @Published var hasManualEdits = false
    /// Color vision deficiency simulated across the whole app UI (.normal = off).
    @Published var previewCVD: CVDType = .normal
    /// 잠긴 자리를 눌렀을 때 그 기능이 든 칸을 앞세운 페이월 (→ PaywallView). 단축어도 여기로 보낸다.
    @Published var paywall: PlanFeature?
    /// 앱 메뉴 ▸ 요금제 보기 — 기능과 상관없이 요금제 전체를 연다.
    @Published var showsPlans = false

    private let sampler = NSColorSampler()

    /// Re-derive all four variants from a single light-mode base color.
    func applyBase(_ hex: String) {
        guard let rgb = RGB(hex: hex) else { return }
        set = VariantDeriver.derive(fromLight: rgb.hexString)
        baseHex = rgb.hexString
        hasManualEdits = false
    }

    /// Sample any pixel on screen. Esc cancels, and then `picked` is never called.
    func sampleScreen(_ picked: @escaping @MainActor (String) -> Void) {
        sampler.show { color in
            guard let hex = color?.hexString else { return }
            Task { @MainActor in picked(hex) }
        }
    }

    /// Sample any pixel on screen and make it the working color.
    func pickFromScreen(switchToColor: Bool = false) {
        sampleScreen { [weak self] hex in
            self?.applyBase(hex)
            if switchToColor { self?.section = .color }
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}

@main
struct TetraTintApp: App {
    @StateObject private var store = PaletteStore()
    @StateObject private var appState = AppState.shared
    @AppStorage(MenuBarPicker.enabledKey) private var menuBarPickerEnabled = true

    /// Read once per launch so a flag that flips mid-session never swaps the root view.
    private let satisfactionPromptEnabled: Bool

    init() {
        // 사용량 기록(리뷰 질문의 근거) · 익명 사용 통계 · 원격 킬스위치 갱신.
        // 전부 실패해도 앱 동작에는 영향이 없다. (macOS 에서 MetricKit 진단은 LeeoKit 안에서 no-op.)
        LeeoKit.bootstrap(TetraTintSpec.self, flags: TetraTintFlag.self)
        satisfactionPromptEnabled = LeeoRemoteFlags.isEnabled(TetraTintFlag.satisfactionPromptEnabled)
        // 팁 말풍선은 첫 실행 안내가 끝난 뒤에 켠다 (→ ContentView.onChange(hasSeenOnboarding)).
        if UserDefaults.standard.bool(forKey: OnboardingState.storageKey) { TetraTintTips.configure() }
    }

    var body: some Scene {
        WindowGroup {
            root
                .arabicNumbers()
                // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
                .leeoFeedbackReplyNotice(TetraTintSpec.self)
                // 감사 · 축하, 그리고 두 번째 실행부터 Siri 에게 할 말을 한 번 알린다 (LeeoKit).
                .leeoCelebrations(appName: TetraTintSpec.displayName)
                .environmentObject(store)
                .environmentObject(appState)
                .frame(minWidth: 860, minHeight: 620)
                // 영수증 · 상품 · 구독을 읽는다 (→ PurchaseManager). 팁 결제도 같은 리스너가 받는다.
                .task { await PurchaseManager.shared.refresh() }
        }
        // 창이 없어도(뒤에서 켜짐 · 창을 닫음) 요금제와 설정에 맞춰 메뉴바 스포이드를 세우고 치운다.
        .onChange(of: menuBarPickerEnabled && PurchaseManager.shared.allows(.menuBarPicker), initial: true) { _, visible in
            MenuBarPicker.shared.setVisible(visible)
        }
        .commands {
            TetraTintPlanCommands()
            TetraTintHelpCommands()
        }

        Settings {
            TetraTintSettingsView()
                .arabicLayout()
        }
    }

    /// 만족도 질문은 의미 있는 일(저장 · 내보내기)을 한 뒤에만, 조건이 맞을 때 스스로 뜬다.
    @ViewBuilder
    private var root: some View {
        if satisfactionPromptEnabled {
            ContentView().leeoSatisfactionCheck(TetraTintSpec.self)
        } else {
            ContentView()
        }
    }
}

// MARK: - Root navigation

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @EnvironmentObject private var store: PaletteStore
    @StateObject private var fly = FlyOverlayModel()
    @AppStorage(OnboardingState.storageKey) private var hasSeenOnboarding = false
    @State private var showOnboarding = false
    /// 새 설치에서 저절로 뜬 안내만 끝냄 · 건너뜀을 센다 (도움말로 다시 연 것은 세지 않는다).
    @State private var reportsOnboarding = false
    /// 구독 졸업 제안 (구독 6개월째 · 갱신 7일 전에 한 번씩).
    @State private var showGraduation = false
    private let purchases = PurchaseManager.shared

    private let pickTip = PickFromScreenTip()
    private let colorVisionTip = ColorVisionPreviewTip()

    var body: some View {
        ZStack(alignment: .top) {
            // The whole app, rendered through the active color-vision simulation.
            splitView

            // Swatches in flight from an "add" button to the Palette sidebar row.
            ForEach(fly.flights) { flight in
                FlyingSwatch(flight: flight, target: fly.target) { fly.finish(flight.id) }
            }

            // Kept outside the simulated layer so it stays truthful and legible.
            if appState.previewCVD != .normal {
                CVDPreviewBanner(type: appState.previewCVD) {
                    appState.previewCVD = .normal
                }
                .arabicLayout()
            }
        }
        .background(CVDWindowFilter(type: appState.previewCVD))
        .coordinateSpace(name: FlyOverlayModel.spaceName)
        .environmentObject(fly)
        .onPreferenceChange(PaletteAnchorKey.self) { fly.target = $0 }
        .onChange(of: appState.previewCVD) { newValue in
            if newValue != .normal { colorVisionTip.invalidate(reason: .actionPerformed) }
        }
        .onChange(of: appState.section) { newValue in
            // Clear the "new colors" badge once the user looks at the palette.
            if newValue == .palette { store.unseenCount = 0 }
        }
        // Scale every semantic text style up one step so the whole app reads larger.
        .dynamicTypeSize(.xLarge)
        .sheet(isPresented: $showOnboarding) {
            TetraTintOnboardingView(onFinish: finishOnboarding)
                .environmentObject(store)
                .environmentObject(appState)
                .interactiveDismissDisabled()
                .arabicLayout()
        }
        .sheet(item: $appState.paywall) { feature in
            PaywallView(highlight: feature)
                .arabicLayout()
        }
        .sheet(isPresented: $appState.showsPlans) {
            PaywallView()
                .arabicLayout()
        }
        // App Store 이벤트 링크(<번들 ID>://paywall)로 열리면 요금제를 띄운다 (LeeoKit).
        .leeoPaywallLink(isPresented: $appState.showsPlans)
        .sheet(isPresented: $showGraduation) {
            LeeoGraduationOfferView(graduate: purchases.graduateProduct) {
                await purchases.refresh()
            }
            .arabicLayout()
        }
        .onChange(of: purchases.subscription, initial: true) { _, _ in
            if purchases.takeGraduationOffer() { showGraduation = true }
        }
        .onAppear {
            guard !hasSeenOnboarding, !OnboardingState.isAutomatedLaunch else { return }
            // People who already saved colors before this guide existed know the app.
            if store.items.isEmpty {
                reportsOnboarding = true
                showOnboarding = true
            } else {
                hasSeenOnboarding = true
            }
        }
        .onChange(of: hasSeenOnboarding) { seen in
            // Help ▸ Welcome to TetraTint (or Settings) asks for the guide again.
            if seen { TetraTintTips.configure() } else { showOnboarding = true }
        }
    }

    /// 허브 품질 탭의 온보딩 줄 — 새 설치 중 안내를 끝까지 지났는지, 건너뛰었는지.
    private func finishOnboarding(skipped: Bool) {
        showOnboarding = false
        hasSeenOnboarding = true
        guard reportsOnboarding else { return }
        reportsOnboarding = false
        LeeoAnalyticsCenter.track(.custom(name: skipped ? "onboarding_skipped" : "onboarding_completed", parameters: [:]))
    }

    private var splitView: some View {
        NavigationSplitView {
            sidebar.arabicLayout()
        } detail: {
            // 피사계 심도: 요금제 시트가 뜬 동안 작업 화면이 뒤로 물러난다.
            detail.arabicLayout()
                .leeoDepth(appState.paywall != nil || appState.showsPlans)
        }
        .toolbar {
            ToolbarItem {
                Button {
                    pickTip.invalidate(reason: .actionPerformed)
                    appState.pickFromScreen(switchToColor: true)
                } label: {
                    Label("Pick color from screen", systemImage: "eyedropper")
                }
                .help("Pick a color from anywhere on screen and make it the working color")
                .popoverTip(pickTip)
            }
            ToolbarItem {
                Menu {
                    Picker("Color vision preview", selection: $appState.previewCVD) {
                        CVDTypeOptions()
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label("Color vision preview",
                          systemImage: appState.previewCVD == .normal
                            ? "eye" : "eye.trianglebadge.exclamationmark.fill")
                }
                .help("Preview the whole app as someone with color vision deficiency sees it")
                .popoverTip(colorVisionTip)
            }
        }
    }

    private var sidebar: some View {
        // Each row is a plain Button that sets the section directly. This does
        // not rely on List/NavigationSplitView selection binding (which was
        // silently swallowing clicks) — a plain Button reliably fires on click.
        List {
            ForEach(AppSection.allCases) { section in
                Button {
                    appState.section = section
                } label: {
                    HStack {
                        Label {
                            Text(LocalizedStringKey(section.rawValue))
                        } icon: {
                            Image(systemName: section.icon)
                        }
                        Spacer()
                        if section == .palette, store.unseenCount > 0 {
                            Text("\(store.unseenCount)")
                                .font(.caption.bold())
                                .leeoRolling(store.unseenCount)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Color.accentColor, in: Capsule())
                                .foregroundStyle(.white)
                                .accessibilityLabel(Text("\(store.unseenCount) new colors"))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // 선택은 배경색만이 아니라 VoiceOver 에도 알린다.
                .accessibilityAddTraits(appState.section == section ? .isSelected : [])
                .listRowBackground(
                    appState.section == section
                        ? Color.accentColor.opacity(0.18)
                        : Color.clear
                )
                .background(paletteAnchor(for: section))
            }
        }
        .navigationSplitViewColumnWidth(min: 180, ideal: 200)
    }

    @ViewBuilder
    private var detail: some View {
        switch appState.section {
        case .color: ColorWorkspaceView()
        case .dynamicType: DynamicTypeView()
        case .systemColors: SystemColorsView()
        case .palette: PaletteView()
        }
    }

    /// Publishes the Palette row's center so flights know where to land.
    @ViewBuilder
    private func paletteAnchor(for section: AppSection) -> some View {
        if section == .palette {
            GeometryReader { proxy in
                let f = proxy.frame(in: .named(FlyOverlayModel.spaceName))
                Color.clear.preference(
                    key: PaletteAnchorKey.self,
                    value: CGPoint(x: f.midX, y: f.midY)
                )
            }
        }
    }
}
