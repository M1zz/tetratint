import SwiftUI
import LeeoKit

/// TetraTint ▸ Settings… (⌘,) — 요금제 · 피드백 · 리뷰.
struct TetraTintSettingsView: View {
    private static let subscriptionsURL = URL(string: "https://apps.apple.com/account/subscriptions")!

    // 요금제 (→ PurchaseManager.swift, PaywallView.swift)
    private let purchases = PurchaseManager.shared
    @State private var showingPaywall = false
    /// 페이월을 평생으로 골라 둔 채 여는가 ('평생으로 바꾸기').
    @State private var paywallTerm: PlanTerm = .yearly
    /// 잠긴 기능에서 연 페이월이면 그 기능.
    @State private var paywallFeature: PlanFeature?
    /// 구독을 평생으로 바꾸는 시트 (→ LeeoGraduationOfferView).
    @State private var showingGraduation = false
    @State private var restoreMessage: String?
    @AppStorage(MenuBarPicker.enabledKey) private var showsMenuBarPicker = true

    var body: some View {
        // LeeoSupportSection 의 "피드백 보내기" 는 NavigationLink 라 스택 안에 있어야 열린다.
        NavigationStack {
            Form {
                planSection

                Section { menuBarRow }

                Section {
                    LeeoSupportSection<TetraTintSpec>()
                    // 앞으로 만들 기능 — 원본은 TetraTintRoadmap.swift
                    NavigationLink(LeeoRoadmapText.entry) { RoadmapScreen() }
                    // 친구에게 소개하기 — App Store ID 가 없으면 그리지 않는다
                    LeeoShareAppLink<TetraTintSpec>()
                } header: {
                    Text("Support")
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 460)
        .frame(minHeight: 560)
        .sheet(isPresented: $showingPaywall) {
            PaywallView(highlight: paywallFeature, initialTerm: paywallTerm)
                .arabicLayout()
        }
        .sheet(isPresented: $showingGraduation) {
            LeeoGraduationOfferView(graduate: purchases.graduateProduct) {
                await purchases.refresh()
            }
            .arabicLayout()
        }
    }

    /// 지금 쓰는 칸 · 요금제 보기 · 구독 관리 · 평생으로 바꾸기 · 회원 카드 · 응원 · 선물 · 구매 복원.
    private var planSection: some View {
        Section {
            // 산 사람은 눌러서 내 회원 카드로 들어간다
            LeeoPlanLink<TetraTintSpec>(purchases.tier.plan) {
                LabeledContent("Your plan", value: purchases.tier.title)
            } plans: {
                PaywallView()
            }
            if purchases.isEarlyUser {
                Text("You were here before plans existed, so Pro is yours to keep.")
                    .foregroundStyle(.secondary)
            }
            if purchases.tier < .pro {
                Button("See Plans") { openPaywall(.yearly) }
            }
            if purchases.subscription != nil {
                Link(LeeoLadderText.manageSubscription, destination: Self.subscriptionsURL)
            }
            // 구독 중인 사람에게만 선다 — 아니면 '요금제 보기' 와 같은 창이라 겹친다. 졸업가가 있으면 그쪽으로.
            if purchases.subscription != nil, !purchases.ownsLifetimePro, !purchases.ownsPlusLifetime {
                Button(LeeoLadderText.switchToLifetimeEntry) {
                    if purchases.graduateProduct != nil {
                        showingGraduation = true
                    } else {
                        openPaywall(.lifetime)
                    }
                }
            }
            // 개발자 응원하기: 판매 중인 팁이 있어야 선다
            LeeoTipJarLink<TetraTintSpec>(tipJar: purchases.tipJar)
            if let first = purchases.store.gifts.first, let last = purchases.store.gifts.last {
                GiftLink(first: first, last: last, gifts: purchases.store.gifts)
            }
            Button("Restore Purchases") {
                Task {
                    restoreMessage = nil
                    await purchases.restore()
                    if purchases.tier == .free { restoreMessage = purchases.failureMessage }
                }
            }
            .disabled(purchases.isWorking)
            .leeoShake(trigger: restoreMessage, when: restoreMessage != nil)
            if let restoreMessage {
                Text(restoreMessage)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(LeeoTipText.planSection)
        }
    }

    @ViewBuilder
    private var menuBarRow: some View {
        if let lock = purchases.lock(.menuBarPicker) {
            Button { openPaywall(.yearly, for: lock) } label: {
                Label("Show eyedropper in menu bar", systemImage: "lock")
            }
        } else {
            Toggle("Show eyedropper in menu bar", isOn: $showsMenuBarPicker)
        }
    }

    private func openPaywall(_ term: PlanTerm, for feature: PlanFeature? = nil) {
        paywallFeature = feature
        paywallTerm = term
        showingPaywall = true
    }
}

/// TetraTint 메뉴 ▸ 설정 바로 아래 '요금제 보기'. 인앱 상품을 찾는 가장 눈에 띄는 길이다
/// (설정 안쪽에만 있으면 App Review 가 상품을 못 찾는다 — 가이드라인 2.1(b)).
struct TetraTintPlanCommands: Commands {
    var body: some Commands {
        CommandGroup(after: .appSettings) {
            Button("See Plans") { AppState.shared.showsPlans = true }
        }
    }
}

/// Help 메뉴 끝에 붙는 항목 — 맥 사용자가 도움을 찾으러 가는 자리.
struct TetraTintHelpCommands: Commands {
    @AppStorage(OnboardingState.storageKey) private var hasSeenOnboarding = false
    @Environment(\.openURL) private var openURL

    var body: some Commands {
        CommandGroup(after: .help) {
            Button("Welcome to TetraTint") {
                hasSeenOnboarding = false
            }
            Divider()
            Button("TetraTint Support Page") {
                openURL(TetraTintSpec.legal.supportURL)
            }
            Button("Email the Developer…") {
                openURL(TetraTintSpec.mailURL)
            }
            Button("Message on Instagram (@lee25_ios)") {
                openURL(TetraTintSpec.instagramURL)
            }
        }
    }
}

// MARK: - 선물하기

/// 설정 ▸ 선물하기. 들어가면 칸 · 기간(Plus · Pro 1개월 · 1년)을 고르고 선물하는 한 화면이다(LeeoKit `LeeoGiftPickerView`).
/// ⚠️ 상품이 App Store 에서 와야 줄이 선다(`isAvailable`). 이미 보냈거나 결제만 되고 코드를 못 받은 선물이 있으면 늘 선다.
/// ⚠️ 선물 엔진은 따로 지켜본다 — 상품은 앱이 뜬 뒤에 온다. 적힌 순서대로 불러오므로 마지막이 오면 다 온 것이다.
/// ⚠️ 선물 화면 문구는 LeeoKit 카탈로그(`LeeoGiftText`)에 있다. 설정 줄 "Send a Gift" 만 앱의 Localizable.strings 에 있다.
private struct GiftLink: View {
    @ObservedObject var first: LeeoGiftStore
    @ObservedObject var last: LeeoGiftStore
    let gifts: [LeeoGiftStore]
    @State private var showSupport = false

    private var senders: [LeeoGiftStore] {
        gifts.filter { $0.isAvailable || $0.pendingCount > 0 || !$0.sentGifts.isEmpty }
    }

    var body: some View {
        let senders = self.senders
        if !senders.isEmpty {
            NavigationLink {
                LeeoGiftPickerView<TetraTintSpec>(gifts: senders, showsRedeemLink: false,
                                                  onContactSupport: { showSupport = true })
                    .sheet(isPresented: $showSupport) {
                        NavigationStack {
                            LeeoFeedbackView<TetraTintSpec>(initialType: .bug,
                                                            extraInfo: gifts.flatMap(\.supportLines),
                                                            initialCategory: .purchase)
                        }
                    }
            } label: {
                Label("Send a Gift", systemImage: "gift")
            }
        }
    }
}
