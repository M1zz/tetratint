import SwiftUI
import UniformTypeIdentifiers
import LeeoKit

struct PaletteView: View {
    @EnvironmentObject private var store: PaletteStore
    @EnvironmentObject private var appState: AppState
    private let purchases = PurchaseManager.shared
    /// 설정 ▸ 앞으로 만들 기능의 미리 써 보기 스위치.
    @AppStorage(LeeoPreview.key("backup")) private var previewsBackup = false

    var body: some View {
        Group {
            if store.items.isEmpty {
                emptyState
            } else {
                list
            }
        }
        .navigationTitle("Palette")
        .toolbar {
            if previewsBackup {
                ToolbarItem { backupMenu }
            }
            ToolbarItem {
                let lock = purchases.lock(.importColors)
                Button {
                    if let lock { appState.paywall = lock } else { importColors() }
                } label: {
                    Label("Import Xcode colors", systemImage: lock == nil ? "square.and.arrow.down.on.square" : "lock")
                }
                .help("Import Xcode colors")
            }
            ToolbarItem {
                let lock = purchases.lock(.assetCatalog)
                Button {
                    if let lock {
                        appState.paywall = lock
                    } else if Exporters.exportAssetCatalog(items: store.items) {
                        LeeoEngagement.shared.registerSignificantEvent()
                    }
                } label: {
                    Label("Export .xcassets", systemImage: lock == nil ? "square.and.arrow.up.on.square" : "lock")
                }
                .disabled(store.items.isEmpty)
                .help("Export every saved color as one asset catalog")
            }
        }
    }

    /// .xcassets · .colorset 을 골라 네 모드 색을 그대로 팔레트에 담는다.
    private func importColors() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        guard panel.runModal() == .OK else { return }
        let found = panel.urls.flatMap(ColorSetImporter.read)
        guard !found.isEmpty else {
            let alert = NSAlert()
            alert.messageText = String(localized: "No colors found. Choose an .xcassets or .colorset folder.")
            alert.runModal()
            return
        }
        for color in found { store.add(name: color.name, set: color.set) }
        // 팔레트를 보고 있으니 "새 색" 배지는 필요 없다.
        store.unseenCount = 0
    }

    // MARK: 백업 (미리 써 보기)

    private var backupMenu: some View {
        let lock = purchases.lock(.paletteBackup)
        return Menu {
            Button("Back up palette…") {
                if let lock { appState.paywall = lock } else { backUp() }
            }
            .disabled(store.items.isEmpty)
            Button("Restore palette…") {
                if let lock { appState.paywall = lock } else { restore() }
            }
        } label: {
            Label("Back up and restore palettes", systemImage: lock == nil ? "externaldrive" : "lock")
        }
        .help("Back up and restore palettes")
    }

    private func backUp() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "TetraTint.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try store.backup().write(to: url, options: .atomic) } catch { NSAlert(error: error).runModal() }
    }

    private func restore() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try store.restore(from: Data(contentsOf: url))
            store.unseenCount = 0
        } catch {
            let alert = NSAlert()
            alert.messageText = String(localized: "This file isn’t a TetraTint palette backup.")
            alert.runModal()
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "square.grid.2x2")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("No saved colors")
                .font(.title3.weight(.semibold))
            Text("Generate a color and save it here, then export your whole brand palette as one .xcassets catalog.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Fixed width shared by the header labels and every swatch column so the
    /// whole table lines up in vertical columns regardless of label length.
    static let nameColumnWidth: CGFloat = 160
    static let variantColumnWidth: CGFloat = 92

    /// Column header, aligned to the exact same widths as each row below it.
    private var columnHeader: some View {
        HStack(spacing: 12) {
            Text("Color")
                .frame(width: PaletteView.nameColumnWidth, alignment: .leading)
            ForEach(Appearance.allCases) { appearance in
                Text(appearance.shortLabel)
                    .frame(width: PaletteView.variantColumnWidth)
                    .help(appearance.roleDescription)
            }
            Spacer(minLength: 0)
        }
        .font(.callout.weight(.semibold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                // 저장·내보내기로 덕을 본 Pro 에게만, 모아 둔 팔레트를 보는 자리에서 드물게 응원을 부탁한다.
                if purchases.tier == .pro {
                    LeeoTipAskSlot<TetraTintSpec>(tipJar: purchases.tipJar, reached: TetraTintTipMoments.reachedNow)
                }
                // 무료 칸이 꽉 찼으면 한 줄로 알린다. 이미 담긴 색은 몇 개든 보고 지운다.
                if purchases.paletteLock(existing: store.items.count) != nil {
                    Button {
                        appState.paywall = .unlimitedPalette
                    } label: {
                        Label(PlanFeature.unlimitedPalette.reasonTitle, systemImage: "lock")
                    }
                    .buttonStyle(.link)
                    .font(.body)
                }
                columnHeader
                ForEach(store.items) { item in
                    PaletteRow(
                        item: item,
                        isNew: item.id == store.lastAddedID,
                        onExport: {
                            if let lock = purchases.lock(.colorSetFiles) {
                                appState.paywall = lock
                            } else if Exporters.exportColorSet(name: item.name, set: item.set) {
                                LeeoEngagement.shared.registerSignificantEvent()
                            }
                        },
                        onDelete: { store.remove(item) }
                    )
                }
            }
            .padding(20)
        }
    }
}

// MARK: - Row

private struct PaletteRow: View {
    let item: PaletteItem
    let isNew: Bool
    let onExport: () -> Void
    let onDelete: () -> Void

    /// Drives the pop-in: the row starts small + transparent, then springs into place.
    @State private var landed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            Text(item.name)
                .font(.system(.title3, design: .nameDesign))
                .frame(width: PaletteView.nameColumnWidth, alignment: .leading)

            ForEach(Appearance.allCases) { appearance in
                VStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(hex: item.set[appearance]))
                        .frame(width: 72, height: 26)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                        )
                    Text(item.set[appearance])
                        .font(.system(.body, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                .frame(width: PaletteView.variantColumnWidth)
                .help(Text(verbatim: "\(appearance.displayName): \(item.set[appearance].colorName)"))
                .swatchAccessibility(role: appearance.shortLabel, hex: item.set[appearance])
            }

            Spacer(minLength: 0)

            Button(action: onExport) {
                Image(systemName: "square.and.arrow.down")
            }
            .help("Export \(item.name).colorset")
            .accessibilityLabel(Text("Export \(item.name).colorset"))

            Button(role: .destructive, action: onDelete) {
                Image(systemName: "trash")
            }
            .help("Delete")
            .accessibilityLabel(Text("Delete \(item.name)"))
        }
        .padding(12)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 10))
        // 동작 줄이기에서는 튀어나오지 않고 서서히 나타나기만 한다.
        .scaleEffect(landed || reduceMotion ? 1 : 0.3)
        .opacity(landed ? 1 : 0)
        .onAppear {
            guard isNew else {
                landed = true
                return
            }
            // Bouncy spring overshoots past 1.0 so the row visibly pops in.
            withAnimation(reduceMotion ? .easeOut(duration: 0.25) : .spring(response: 0.4, dampingFraction: 0.5)) {
                landed = true
            }
        }
    }
}

// MARK: - 응원 부탁 순간

/// 팁을 부탁할 순간 — 팔레트에 저장하거나 내보낸 횟수(`LeeoEngagement` 가 센다). 큰 것부터.
enum TetraTintTipMoments {
    static let saves = [100, 30, 10]

    static func reached(saves count: Int) -> [LeeoTipMoment] {
        saves.filter { count >= $0 }.map {
            LeeoTipMoment(id: "saves.\($0)",
                          message: String(localized: "You've saved or exported colors \(count) times with TetraTint",
                                          locale: AppLanguage.locale,
                                          comment: "Tip ask card: how many times colors were saved or exported"))
        }
    }

    static var reachedNow: [LeeoTipMoment] { reached(saves: LeeoEngagement.shared.significantEventCount) }
}
