import SwiftUI

/// "Color vision" lens: how the working color (and any saved palette colors)
/// appear under each color vision deficiency, with conflict detection and
/// safe-palette suggestions.
struct ColorVisionLens: View {
    @EnvironmentObject private var store: PaletteStore
    @EnvironmentObject private var appState: AppState
    private let purchases = PurchaseManager.shared

    /// Colors under inspection: the shared working color first, then any
    /// saved palette colors so conflicts between them can be spotted.
    private var inspected: [(name: String, hex: String)] {
        var result: [(name: String, hex: String)] = [
            (String(localized: "Working color"), appState.set.light)
        ]
        if !isTaste { result += store.items.map { ($0.name, $0.set.light) } }
        return result
    }

    /// **맛보기.** Plus 가 아니면 지금 작업 색 하나를 가장 흔한 유형(녹색맹) 하나로만 보여 준다.
    /// 자물쇠 한 줄 대신 내 색이 어떻게 보이는지를 먼저 보게 한다. 나머지는 아래 단추가 Plus 를 묻는다.
    private var isTaste: Bool { !purchases.allows(.colorVision) }

    /// Grid columns and conflict checks use the missing-cone forms: a pair that
    /// survives 색맹 also survives the milder 색약.
    /// 노안 색감은 Pro.
    private var checked: [CVDType] {
        if isTaste { return [.deuteranopia] }
        return CVDType.missing + (purchases.allows(.agingEyes) ? [.agingEyes] : [])
    }
    private var columns: [CVDType] { [.normal] + checked }

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            simulationGrid
            if !isTaste {
                conflictSection
                safePaletteSection
            }
        }
    }

    // MARK: Simulation grid

    private func stepHeader(_ number: Int, _ title: LocalizedStringKey) -> some View {
        HStack(spacing: 10) {
            Text(verbatim: "\(number)")
                .font(.callout.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Circle().fill(Color.accentColor))
                .accessibilityHidden(true)
            Text(title)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var simulationGrid: some View {
        VStack(alignment: .leading, spacing: 8) {
            stepHeader(1, "Color vision simulation")
                .padding(.bottom, 4)

            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                GridRow {
                    Text("Color")
                        .frame(width: 130, alignment: .leading)
                    ForEach(columns) { type in
                        VStack(spacing: 0) {
                            Text(type.localizedName)
                            Text(type.subtitle)
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                }
                .font(.callout.weight(.medium))
                .foregroundStyle(.secondary)

                ForEach(inspected, id: \.name) { item in
                    GridRow {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.name)
                                .font(.system(.callout, design: .nameDesign))
                            Text(item.hex)
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        .frame(width: 130, alignment: .leading)
                        .accessibilityElement(children: .combine)

                        ForEach(columns) { type in
                            let simulated = simulatedHex(item.hex, type: type)
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color(hex: simulated))
                                .frame(height: 30)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .strokeBorder(Color.primary.opacity(0.12), lineWidth: 1)
                                )
                                .help(Text(verbatim: "\(type.localizedName): \(simulated.colorName), \(simulated)"))
                                .swatchAccessibility(role: type.localizedName, hex: simulated)
                        }
                    }
                }
            }

            // 맛보기에서는 색각 시뮬레이션 전체(Plus)를, 그 뒤로는 노안 색감(Pro)을 묻는다.
            if let lock = purchases.lock(.colorVision) ?? purchases.lock(.agingEyes) {
                Button { appState.paywall = lock } label: {
                    Label(lock.title, systemImage: "lock")
                }
            }
        }
    }

    private func simulatedHex(_ hex: String, type: CVDType) -> String {
        guard let rgb = RGB(hex: hex) else { return hex }
        return CVDSimulator.simulate(rgb, type: type).hexString
    }

    // MARK: Confusable pairs

    private struct Conflict: Identifiable {
        let id = UUID()
        let type: CVDType
        let a: (name: String, hex: String)
        let b: (name: String, hex: String)
        let deltaE: Double
    }

    private var conflicts: [Conflict] {
        var result: [Conflict] = []
        let items = inspected
        for type in checked {
            for i in items.indices {
                for j in items.indices where j > i {
                    guard
                        let ra = RGB(hex: items[i].hex),
                        let rb = RGB(hex: items[j].hex)
                    else { continue }
                    let sa = CVDSimulator.simulate(ra, type: type)
                    let sb = CVDSimulator.simulate(rb, type: type)
                    let d = LabColor.deltaE(sa, sb)
                    if d < 12 {
                        result.append(Conflict(type: type, a: items[i], b: items[j], deltaE: d))
                    }
                }
            }
        }
        return result.sorted { $0.deltaE < $1.deltaE }
    }

    private var conflictSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            stepHeader(2, "Conflict warnings")
                .padding(.bottom, 4)

            if conflicts.isEmpty {
                // 초록 글자는 밝은 바탕에서 대비가 낮다 — 글은 기본색, 아이콘만 초록.
                Label {
                    Text("All color pairs stay distinguishable across every vision type (ΔE ≥ 12)")
                } icon: {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                }
                .font(.body)
            } else {
                ForEach(conflicts) { c in
                    HStack(spacing: 10) {
                        Image(systemName: c.deltaE < 6 ? "exclamationmark.triangle.fill" : "exclamationmark.circle")
                            .foregroundStyle(c.deltaE < 6 ? .red : .orange)

                        HStack(spacing: 4) {
                            swatchPair(c.a.hex, type: c.type)
                            swatchPair(c.b.hex, type: c.type)
                        }
                        .accessibilityHidden(true)

                        Text("\(c.a.name) ↔ \(c.b.name)")
                            .font(.system(.callout, design: .nameDesign))

                        Text("ΔE \(String(format: "%.1f", c.deltaE)) under \(c.type.localizedName)")
                            .font(.callout)
                            .foregroundStyle(.secondary)

                        Spacer()
                    }
                    .padding(8)
                    .background(Color(nsColor: .controlBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .accessibilityElement(children: .combine)
                }
                Text("Do not rely on color alone. Pair it with icons, patterns, or labels, or switch to a safe palette below.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func swatchPair(_ hex: String, type: CVDType) -> some View {
        let sim = simulatedHex(hex, type: type)
        return RoundedRectangle(cornerRadius: 4)
            .fill(Color(hex: sim))
            .frame(width: 26, height: 18)
            .overlay(
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
            )
    }

    // MARK: Safe palettes

    private var safePaletteSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            stepHeader(3, "Recommended safe palettes")
                .padding(.bottom, 4)

            ForEach(SafePalette.all) { palette in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(palette.name)
                            .font(.body.weight(.medium))
                        Text(palette.source)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .frame(width: 160, alignment: .leading)

                    HStack(spacing: 4) {
                        ForEach(palette.hexes, id: \.self) { hex in
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color(hex: hex))
                                .frame(width: 30, height: 24)
                                .help(Text(verbatim: "\(hex.colorName), \(hex)"))
                                .swatchAccessibility(role: palette.name, hex: hex)
                        }
                    }

                    Spacer()

                    FlyingAddButton(colors: palette.hexes.map { Color(hex: $0) },
                                    lock: purchases.lock(.safePalettes)
                                        ?? purchases.paletteLock(existing: store.items.count,
                                                                 adding: palette.hexes.count)) {
                        for (index, hex) in palette.hexes.enumerated() {
                            let name = palette.name.replacingOccurrences(of: "–", with: "")
                                .replacingOccurrences(of: " ", with: "") + "\(index + 1)"
                            store.add(name: name, set: VariantDeriver.derive(fromLight: hex))
                        }
                    } label: {
                        Text("Add to palette")
                    }
                    .help("Derive each color into four variants and save to the palette")
                }
                .padding(10)
                .background(Color(nsColor: .controlBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}
