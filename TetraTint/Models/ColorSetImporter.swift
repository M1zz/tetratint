import Foundation
import CoreGraphics

/// Xcode 색 파일(.xcassets · .colorset)을 읽어 네 모드 색으로 바꾼다.
enum ColorSetImporter {

    struct Imported: Equatable {
        let name: String
        let set: AppearanceSet
    }

    /// 고른 폴더와 그 안의 모든 .colorset 을 이름 순으로 읽는다. 시스템 색을 가리키기만 하는 세트는 건너뛴다.
    static func read(_ url: URL) -> [Imported] {
        var folders = [url]
        if let found = FileManager.default.enumerator(at: url, includingPropertiesForKeys: nil) {
            folders += found.compactMap { $0 as? URL }
        }
        return folders
            .filter { $0.pathExtension == "colorset" }
            .sorted { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
            .compactMap { folder in
                guard let data = try? Data(contentsOf: folder.appendingPathComponent("Contents.json")),
                      let set = appearanceSet(from: data) else { return nil }
                return Imported(name: folder.deletingPathExtension().lastPathComponent, set: set)
            }
    }

    /// 비어 있는 모드는 새로 지어내지 않고 Xcode 처럼 더 기본인 모드의 색을 쓴다.
    static func appearanceSet(from data: Data) -> AppearanceSet? {
        guard let file = try? JSONDecoder().decode(File.self, from: data) else { return nil }
        func hex(dark: Bool, high: Bool) -> String? {
            let matches = file.colors.filter { $0.isDark == dark && $0.isHigh == high }
            // 기기별 색이 섞여 있으면 모든 기기용(universal)이 먼저다.
            return (matches.filter { $0.idiom == "universal" } + matches)
                .lazy.compactMap { $0.color?.hex }.first
        }
        guard let light = hex(dark: false, high: false) else { return nil }
        let dark = hex(dark: true, high: false)
        return AppearanceSet(
            light: light,
            lightHighContrast: hex(dark: false, high: true) ?? light,
            dark: dark ?? light,
            darkHighContrast: hex(dark: true, high: true) ?? dark ?? light
        )
    }

    // MARK: Contents.json

    private struct File: Decodable { let colors: [Entry] }

    private struct Entry: Decodable {
        struct Trait: Decodable { let appearance: String; let value: String }
        let idiom: String?
        let appearances: [Trait]?
        let color: Value?

        var isDark: Bool { has("luminosity", "dark") }
        var isHigh: Bool { has("contrast", "high") }
        private func has(_ name: String, _ value: String) -> Bool {
            appearances?.contains { $0.appearance == name && $0.value == value } ?? false
        }
    }

    private struct Value: Decodable {
        let space: String?
        let components: [String: String]?

        enum CodingKeys: String, CodingKey { case space = "color-space", components }

        /// sRGB hex. Display P3 같은 넓은 색은 sRGB 로 바꾼다.
        var hex: String? {
            guard let components else { return nil }
            let names = components["white"] == nil ? ["red", "green", "blue"] : ["white"]
            let values = names.compactMap { components[$0].flatMap(Self.number) }
            guard values.count == names.count,
                  let from = CGColorSpace(name: spaceName),
                  let to = CGColorSpace(name: CGColorSpace.sRGB),
                  let c = CGColor(colorSpace: from, components: values + [1])?
                    .converted(to: to, intent: .relativeColorimetric, options: nil)?.components,
                  c.count >= 3 else { return nil }
            return RGB(r: c[0] * 255, g: c[1] * 255, b: c[2] * 255).hexString
        }

        private var spaceName: CFString {
            switch space {
            case "display-p3": CGColorSpace.displayP3
            case "extended-linear-srgb": CGColorSpace.extendedLinearSRGB
            case "gray-gamma-22": CGColorSpace.genericGrayGamma2_2
            case "extended-gray": CGColorSpace.extendedGray
            default: CGColorSpace.sRGB
            }
        }

        /// Xcode 는 "0xFF" · "255" · "1.000" 세 가지로 적는다.
        private static func number(_ text: String) -> CGFloat? {
            if text.lowercased().hasPrefix("0x") { return Int(text.dropFirst(2), radix: 16).map { CGFloat($0) / 255 } }
            if text.contains(".") { return Double(text).map { CGFloat($0) } }
            return Int(text).map { CGFloat($0) / 255 }
        }
    }
}
