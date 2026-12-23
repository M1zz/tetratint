import XCTest

final class ColorMathTests: XCTestCase {

    func testHexParsingAcceptsCommonForms() {
        XCTAssertEqual(RGB(hex: "#007AFF"), RGB(r: 0, g: 122, b: 255))
        XCTAssertEqual(RGB(hex: "007aff"), RGB(r: 0, g: 122, b: 255))
        XCTAssertEqual(RGB(hex: "  #fff \n"), RGB(r: 255, g: 255, b: 255))
    }

    func testHexParsingRejectsGarbage() {
        XCTAssertNil(RGB(hex: ""))
        XCTAssertNil(RGB(hex: "#12345"))
        XCTAssertNil(RGB(hex: "#GGGGGG"))
        XCTAssertNil(RGB(hex: "#1234567"))
    }

    func testHexStringRoundTripsAndClamps() {
        XCTAssertEqual(RGB(hex: "#5AC8FA")?.hexString, "#5AC8FA")
        XCTAssertEqual(RGB(r: -20, g: 300, b: 127.6).hexString, "#00FF80")
    }

    func testHSLRoundTripKeepsTheColor() {
        for hex in ["#007AFF", "#FF3B30", "#34C759", "#AF52DE", "#808080", "#000000", "#FFFFFF"] {
            let rgb = RGB(hex: hex)!
            XCTAssertEqual(rgb.hsl.rgb.hexString, hex, "HSL round trip changed \(hex)")
        }
    }

    func testWCAGContrastMatchesKnownValues() {
        // Black on white is the maximum, 21:1.
        XCTAssertEqual(WCAG.contrast(hex: "#000000", hex: "#FFFFFF"), 21, accuracy: 0.001)
        // Contrast is symmetric and a color against itself is 1:1.
        XCTAssertEqual(WCAG.contrast(hex: "#007AFF", hex: "#FFFFFF"),
                       WCAG.contrast(hex: "#FFFFFF", hex: "#007AFF"), accuracy: 1e-9)
        XCTAssertEqual(WCAG.contrast(hex: "#777777", hex: "#777777"), 1, accuracy: 1e-9)
        // #767676 on white is the well-known 4.54:1 boundary gray.
        XCTAssertEqual(WCAG.contrast(hex: "#767676", hex: "#FFFFFF"), 4.54, accuracy: 0.01)
        // Unparsable input is treated as "no contrast" rather than crashing.
        XCTAssertEqual(WCAG.contrast(hex: "nope", hex: "#FFFFFF"), 1)
    }

    func testColorNamesFollowHueAndLightness() {
        XCTAssertEqual("#FF0000".colorName, "Red")
        XCTAssertEqual("#000000".colorName, "Black")
        XCTAssertEqual("#FFFFFF".colorName, "White")
        XCTAssertEqual("#00008B".colorName, "Dark Blue")
        XCTAssertEqual("not a color".colorName, "not a color")
    }
}

final class VariantDeriverTests: XCTestCase {

    private let white = RGB(r: 255, g: 255, b: 255)
    private let black = RGB(r: 0, g: 0, b: 0)

    func testLightVariantIsTheBaseColor() {
        XCTAssertEqual(VariantDeriver.derive(fromLight: "#007aff").light, "#007AFF")
    }

    /// The promise of the Generator: the high-contrast variants always clear
    /// 4.5:1 on white (light) and 7:1 on black (dark), whatever the base color.
    func testHighContrastVariantsMeetTheirThresholds() {
        let bases = ["#007AFF", "#FFCC00", "#34C759", "#FF2D55", "#5AC8FA", "#FFFFFF",
                     "#000000", "#808080", "#F2F2F7", "#1C1C1E", "#AF52DE", "#00C7BE"]
        for base in bases {
            let set = VariantDeriver.derive(fromLight: base)
            let lightHC = RGB(hex: set.lightHighContrast)!
            let darkHC = RGB(hex: set.darkHighContrast)!
            XCTAssertGreaterThanOrEqual(WCAG.contrast(lightHC, white), 4.5, "Light HC of \(base) = \(set.lightHighContrast)")
            XCTAssertGreaterThanOrEqual(WCAG.contrast(darkHC, black), 7, "Dark HC of \(base) = \(set.darkHighContrast)")
        }
    }

    func testDarkVariantIsNotDarkerThanTheBase() {
        for base in ["#007AFF", "#FF3B30", "#34C759"] {
            let set = VariantDeriver.derive(fromLight: base)
            XCTAssertGreaterThanOrEqual(RGB(hex: set.dark)!.hsl.l, RGB(hex: base)!.hsl.l - 0.5)
        }
    }

    func testInvalidBaseFallsBackToBlackAndWhite() {
        let set = VariantDeriver.derive(fromLight: "oops")
        XCTAssertEqual(set, AppearanceSet(light: "#000000", lightHighContrast: "#000000",
                                          dark: "#FFFFFF", darkHighContrast: "#FFFFFF"))
    }

    func testSubscriptReadsAndWritesEachAppearance() {
        var set = VariantDeriver.derive(fromLight: "#007AFF")
        set[.darkHighContrast] = "#123456"
        XCTAssertEqual(set.darkHighContrast, "#123456")
        XCTAssertEqual(set[.light], set.light)
    }
}

final class CVDSimulationTests: XCTestCase {

    func testNormalVisionIsIdentity() {
        let c = RGB(hex: "#FF3B30")!
        XCTAssertEqual(CVDSimulator.simulate(c, type: .normal), c)
    }

    func testGrayscaleProducesNeutralGrayWithSameLuminance() {
        let c = RGB(hex: "#34C759")!
        let g = CVDSimulator.simulate(c, type: .grayscale)
        XCTAssertEqual(g.r, g.g, accuracy: 1e-9)
        XCTAssertEqual(g.g, g.b, accuracy: 1e-9)
        XCTAssertEqual(g.luminance, c.luminance, accuracy: 0.001)
    }

    func testSimulationKeepsBlackAndWhite() {
        for type in CVDType.allCases {
            XCTAssertEqual(CVDSimulator.simulate(RGB(hex: "#000000")!, type: type).hexString, "#000000", "\(type)")
            // 노래진 수정체는 흰색도 누렇게 보는 것이 맞다 (→ testAgingEyes…).
            guard type != .agingEyes else { continue }
            XCTAssertEqual(CVDSimulator.simulate(RGB(hex: "#FFFFFF")!, type: type).hexString, "#FFFFFF", "\(type)")
        }
    }

    /// 나이 든 눈: 흰색은 누렇게, 파랑은 가장 많이 어두워진다. 흰 바탕의 노랑은 더 구별하기 어렵다.
    func testAgingEyesYellowWhiteAndDimBlueMost() {
        let white = CVDSimulator.simulate(RGB(hex: "#FFFFFF")!, type: .agingEyes)
        XCTAssertGreaterThan(white.r, white.g)
        XCTAssertGreaterThan(white.g, white.b)
        let kept = { (hex: String) in
            CVDSimulator.simulate(RGB(hex: hex)!, type: .agingEyes).luminance / RGB(hex: hex)!.luminance
        }
        XCTAssertLessThan(kept("#0000FF"), kept("#00FF00"))
        XCTAssertLessThan(kept("#00FF00"), kept("#FF0000"))
        let yellow = RGB(hex: "#FFFFCC")!, paper = RGB(hex: "#FFFFFF")!
        XCTAssertLessThan(LabColor.deltaE(CVDSimulator.simulate(yellow, type: .agingEyes), white),
                          LabColor.deltaE(yellow, paper))
    }

    /// Red and green are the classic pair that protan and deutan viewers confuse:
    /// they must end up much closer together than they are for normal vision.
    func testRedGreenCollapsesForProtanAndDeutan() {
        let red = RGB(hex: "#D55E00")!, green = RGB(hex: "#009E73")!
        let normal = LabColor.deltaE(red, green)
        for type in [CVDType.protanopia, .deuteranopia] {
            let d = LabColor.deltaE(CVDSimulator.simulate(red, type: type),
                                    CVDSimulator.simulate(green, type: type))
            XCTAssertLessThan(d, normal * 0.8, "\(type)")
        }
    }

    /// 색약 sits between normal vision and 색맹: every channel of the weak-cone
    /// result lies between the original color and the missing-cone result.
    func testWeakConeLiesBetweenNormalAndMissingCone() {
        for hex in ["#D55E00", "#009E73", "#0072B2", "#F0E442", "#CC79A7"] {
            let c = RGB(hex: hex)!
            for weak in CVDType.weak {
                let w = CVDSimulator.simulate(c, type: weak)
                let f = CVDSimulator.simulate(c, type: weak.fullForm!)
                for (o, m, x) in [(c.r, w.r, f.r), (c.g, w.g, f.g), (c.b, w.b, f.b)] {
                    XCTAssertGreaterThanOrEqual(m, min(o, x) - 0.5, "\(weak) \(hex)")
                    XCTAssertLessThanOrEqual(m, max(o, x) + 0.5, "\(weak) \(hex)")
                }
                XCTAssertNotEqual(w, c, "\(weak) \(hex)")
            }
        }
    }

    func testDeltaEIsZeroForSameColorAndSymmetric() {
        let a = RGB(hex: "#4477AA")!, b = RGB(hex: "#EE6677")!
        XCTAssertEqual(LabColor.deltaE(a, a), 0, accuracy: 1e-9)
        XCTAssertEqual(LabColor.deltaE(a, b), LabColor.deltaE(b, a), accuracy: 1e-9)
    }

    func testSafePalettesAreAllValidHex() {
        for palette in SafePalette.all {
            for hex in palette.hexes { XCTAssertNotNil(RGB(hex: hex), "\(palette.name): \(hex)") }
        }
    }
}

final class ExportTests: XCTestCase {

    /// The .colorset must be valid JSON with the four appearances Xcode expects.
    func testContentsJSONIsValidAssetCatalogColorSet() throws {
        let set = VariantDeriver.derive(fromLight: "#007AFF")
        let data = try XCTUnwrap(Exporters.contentsJSON(for: set).data(using: .utf8))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let colors = try XCTUnwrap(json["colors"] as? [[String: Any]])
        XCTAssertEqual(colors.count, 4)

        let first = try XCTUnwrap(colors.first?["color"] as? [String: Any])
        let comps = try XCTUnwrap(first["components"] as? [String: String])
        XCTAssertEqual(comps["red"], "0x00")
        XCTAssertEqual(comps["green"], "0x7A")
        XCTAssertEqual(comps["blue"], "0xFF")
    }
}

@MainActor
final class PaletteStoreTests: XCTestCase {
    private let key = "tetratint.palette.v1"

    override func setUp() async throws {
        UserDefaults.standard.removeObject(forKey: key)
    }

    override func tearDown() async throws {
        UserDefaults.standard.removeObject(forKey: key)
    }

    func testNamesAreDeduplicatedSoExportsNeverCollide() {
        let store = PaletteStore()
        let set = VariantDeriver.derive(fromLight: "#007AFF")
        store.add(name: "brand", set: set)
        store.add(name: "brand", set: set)
        store.add(name: "brand", set: set)
        XCTAssertEqual(store.items.map(\.name), ["brand", "brand2", "brand3"])
    }

    func testBlankNameGetsAPlaceholder() {
        let store = PaletteStore()
        store.add(name: "   ", set: VariantDeriver.derive(fromLight: "#FF3B30"))
        XCTAssertEqual(store.items.first?.name, "Color1")
        XCTAssertEqual(store.unseenCount, 1)
    }

    func testBackupRestoresOnlyMissingColors() throws {
        let store = PaletteStore()
        store.items = []
        store.add(name: "a", set: VariantDeriver.derive(fromLight: "#007AFF"))
        store.add(name: "b", set: VariantDeriver.derive(fromLight: "#FF3B30"))
        let backup = try store.backup()
        store.remove(store.items[0])
        store.add(name: "c", set: VariantDeriver.derive(fromLight: "#34C759"))
        try store.restore(from: backup)
        XCTAssertEqual(store.items.map(\.name), ["b", "c", "a"])
        // 두 번 되돌려도 늘지 않고, 엉뚱한 파일은 팔레트를 건드리지 않는다.
        try store.restore(from: backup)
        XCTAssertThrowsError(try store.restore(from: Data("nope".utf8)))
        XCTAssertEqual(store.items.count, 3)
    }

    func testPalettePersistsAcrossLaunches() {
        let first = PaletteStore()
        first.add(name: "accent", set: VariantDeriver.derive(fromLight: "#34C759"))
        let second = PaletteStore()
        XCTAssertEqual(second.items, first.items)
        second.remove(second.items[0])
        XCTAssertTrue(PaletteStore().items.isEmpty)
    }
}

/// Siri "TetraTint 대비 계산" 의 판정 — WCAG 2 경계값.
final class ContrastLevelTests: XCTestCase {
    func testLevelsAtWCAGThresholds() {
        XCTAssertEqual(WCAG.level(21), .aaa)
        XCTAssertEqual(WCAG.level(7), .aaa)
        XCTAssertEqual(WCAG.level(6.99), .aa)
        XCTAssertEqual(WCAG.level(4.5), .aa)
        XCTAssertEqual(WCAG.level(4.499), .aa)      // 보이는 값 4.50 으로 판정
        XCTAssertEqual(WCAG.level(4.49), .aaLarge)
        XCTAssertEqual(WCAG.level(3), .aaLarge)
        XCTAssertEqual(WCAG.level(2.99), .fail)
    }

    func testHexTextPairs() {
        XCTAssertEqual(WCAG.contrast(hex: "#000", hex: "FFFFFF"), 21, accuracy: 0.001)
        XCTAssertEqual(WCAG.level(WCAG.contrast(hex: "#777777", hex: "#FFFFFF")), .aaLarge)   // 4.48:1
        XCTAssertNil(RGB(hex: "blue"))
    }

    // MARK: 찍은 색의 값 (메뉴바 스포이드)

    func testColorValueStrings() {
        let blue = RGB(hex: "#1A73E8")!
        XCTAssertEqual(blue.rgbString, "rgb(26, 115, 232)")
        XCTAssertEqual(blue.hslString, "hsl(214, 82%, 51%)")
        XCTAssertEqual(RGB(hex: "#FFFFFF")!.hslString, "hsl(0, 0%, 100%)")
        // 색상각 359.8° 는 360 이 아니라 0 으로 쓴다.
        XCTAssertEqual(RGB(hex: "#FF0001")!.hslString, "hsl(0, 100%, 50%)")
    }

    // MARK: 통과하는 가장 가까운 색

    func testClosestPassingColorPassesAndKeepsTheHue() throws {
        for (text, back) in [("#007AFF", "#F2F2F7"), ("#FFCC00", "#FFFFFF"), ("#333333", "#1C1C1E"), ("#808080", "#777777")] {
            let color = RGB(hex: text)!, background = RGB(hex: back)!
            let fixed = try XCTUnwrap(WCAG.closestPassing(color, on: background))
            XCTAssertGreaterThanOrEqual(WCAG.contrast(fixed, background), 4.5, "\(text) on \(back)")
            // 겨우 통과하는 색이어야 한다 — 검정 · 흰색으로 훌쩍 뛰지 않는다.
            XCTAssertLessThan(WCAG.contrast(fixed, background), 4.8, "\(text) on \(back)")
        }
        let blue = RGB(hex: "#007AFF")!
        XCTAssertEqual(WCAG.closestPassing(blue, on: RGB(hex: "#FFFFFF")!)!.hsl.h, blue.hsl.h, accuracy: 1)
        // 시니어 기준 7:1. 중간 회색 배경처럼 어떤 밝기로도 안 되면 권하지 않는다.
        let senior = try XCTUnwrap(WCAG.closestPassing(blue, on: RGB(hex: "#FFFFFF")!, target: WCAG.olderEyesTarget))
        XCTAssertGreaterThanOrEqual(WCAG.contrast(senior, RGB(hex: "#FFFFFF")!), 7)
        XCTAssertNil(WCAG.closestPassing(blue, on: RGB(hex: "#777777")!, target: WCAG.olderEyesTarget))
        // 이미 통과하면 그대로 둔다.
        XCTAssertEqual(WCAG.closestPassing(RGB(hex: "#000000")!, on: RGB(hex: "#FFFFFF")!)?.hexString, "#000000")
    }

}

/// Xcode 색 파일 불러오기.
final class ColorSetImportTests: XCTestCase {

    func testImportReadsBackWhatWeExport() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".xcassets")
        defer { try? FileManager.default.removeItem(at: root) }
        let set = VariantDeriver.derive(fromLight: "#007AFF")
        let folder = root.appendingPathComponent("Brand/primary.colorset")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Exporters.contentsJSON(for: set).write(to: folder.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)

        let expected = [ColorSetImporter.Imported(name: "primary", set: set)]
        XCTAssertEqual(ColorSetImporter.read(root), expected)
        XCTAssertEqual(ColorSetImporter.read(folder), expected)
    }

    func testImportUnderstandsEveryNumberFormAndFillsMissingModes() throws {
        func json(_ space: String, _ r: String, _ g: String, _ b: String) -> Data {
            Data("""
            {"colors":[{"idiom":"universal","color":{"color-space":"\(space)","components":{"red":"\(r)","green":"\(g)","blue":"\(b)","alpha":"1.000"}}},
            {"idiom":"universal","appearances":[{"appearance":"luminosity","value":"dark"}]}]}
            """.utf8)
        }
        for data in [json("srgb", "0xFF", "0x00", "0x33"), json("srgb", "255", "0", "51"), json("srgb", "1.000", "0.000", "0.200")] {
            let set = try XCTUnwrap(ColorSetImporter.appearanceSet(from: data))
            XCTAssertEqual(set, AppearanceSet(light: "#FF0033", lightHighContrast: "#FF0033", dark: "#FF0033", darkHighContrast: "#FF0033"))
        }
        // Display P3 는 sRGB 로 바꾼다 (숫자를 그대로 옮기면 틀린 색이 된다).
        let p3 = try XCTUnwrap(ColorSetImporter.appearanceSet(from: json("display-p3", "0.500", "0.300", "0.300")))
        XCTAssertNotEqual(p3.light, "#804D4D")
        XCTAssertNil(ColorSetImporter.appearanceSet(from: Data("{}".utf8)))
    }
}
