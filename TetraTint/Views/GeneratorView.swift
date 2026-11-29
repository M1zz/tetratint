import SwiftUI
import LeeoKit

/// "Variants" lens: the four appearance variants of the working color plus
/// the export panel. The color itself is edited in the workspace header.
struct VariantsLens: View {
    @EnvironmentObject private var appState: AppState

    @State private var exportTab: ExportTab = .contentsJSON
    @State private var showCopied = false
    private let purchases = PurchaseManager.shared

    private var set: AppearanceSet { appState.set }

    private enum ExportTab: String, CaseIterable, Identifiable {
        case contentsJSON = "Contents.json"
        case uiKit = "UIKit"
        case swiftUIAsset = "SwiftUI (asset)"
        case swiftUICode = "SwiftUI (code)"
        var id: String { rawValue }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            variantGrid
            exportSection
        }
    }

    // MARK: Four-pane grid

    private var variantGrid: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 300), spacing: 12)],
            spacing: 12
        ) {
            ForEach(Appearance.allCases) { appearance in
                VariantCard(
                    appearance: appearance,
                    hex: binding(for: appearance),
                    onManualEdit: { appState.hasManualEdits = true }
                )
            }
        }
    }

    private func binding(for appearance: Appearance) -> Binding<String> {
        Binding(
            get: { appState.set[appearance] },
            set: { newValue in
                appState.set[appearance] = newValue
                if appearance == .light {
                    appState.baseHex = newValue
                }
            }
        )
    }

    // MARK: Export

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            // 창이 좁으면 탭 피커를 제목 아래 줄로 내려 저장 단추가 잘리지 않게 한다.
            ViewThatFits(in: .horizontal) {
                HStack {
                    exportTitle
                    exportPicker
                    Spacer()
                    exportButtons
                }
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        exportTitle
                        Spacer()
                        exportButtons
                    }
                    exportPicker
                }
            }

            ScrollView(.horizontal) {
                Text(AppLanguage.leftToRightLines(exportText))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .keepsLeftToRight()
            .frame(maxHeight: 240)
            .background(Color(nsColor: .textBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
            )
        }
    }

    private var exportTitle: some View {
        Text("Export")
            .font(.title3.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }

    private var exportPicker: some View {
        Picker("Export", selection: $exportTab) {
            ForEach(ExportTab.allCases) { tab in
                Text(tab.rawValue).tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(width: 440)
    }

    @ViewBuilder
    private var exportButtons: some View {
        Button {
            Exporters.copyToClipboard(exportText)
            flashCopied()
            LeeoAnalyticsCenter.track(.custom(name: "color_exported", parameters: [:]))
        } label: {
            Label(showCopied ? "Copied" : "Copy", systemImage: "doc.on.doc")
        }

        // 텍스트 복사는 언제나 무료, 파일째 저장은 Pro.
        let lock = purchases.lock(.colorSetFiles)
        Button {
            if let lock {
                appState.paywall = lock
            } else if Exporters.exportColorSet(name: appState.colorName, set: set) {
                LeeoEngagement.shared.registerSignificantEvent()
                LeeoAnalyticsCenter.track(.custom(name: "color_exported", parameters: [:]))
            }
        } label: {
            Label("Save .colorset", systemImage: lock == nil ? "square.and.arrow.down" : "lock")
        }
    }

    private var exportText: String {
        switch exportTab {
        case .contentsJSON: return Exporters.contentsJSON(for: set)
        case .uiKit: return Exporters.uiKitCode(name: appState.colorName, set: set)
        case .swiftUIAsset: return Exporters.swiftUICode(name: appState.colorName, set: set)
        case .swiftUICode: return Exporters.swiftUIProgrammaticCode(name: appState.colorName, set: set)
        }
    }

    private func flashCopied() {
        showCopied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            showCopied = false
        }
    }
}
