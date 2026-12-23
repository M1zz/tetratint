import SwiftUI
import AppKit

/// 검사한 색과 통과 여부를 정리한 PDF. 디자이너나 고객에게 그대로 넘긴다.
@MainActor
enum ContrastReport {
    /// A4 (72dpi).
    private static let pageSize = CGSize(width: 595, height: 842)
    private static let rowsPerPage = 8

    /// - Returns: 저장했으면 true (취소하거나 실패하면 false).
    static func save(hexes: [String], background: String) -> Bool {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = String(localized: "Contrast report") + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        do {
            try pdf(hexes: hexes, background: background).write(to: url)
            return true
        } catch {
            NSAlert(error: error).runModal()
            return false
        }
    }

    static func pdf(hexes: [String], background: String) -> Data {
        let data = NSMutableData()
        var box = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: data),
              let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return Data() }
        for start in stride(from: 0, to: hexes.count, by: rowsPerPage) {
            let page = ReportPage(hexes: Array(hexes[start..<min(start + rowsPerPage, hexes.count)]),
                                  background: background)
                .frame(width: pageSize.width, height: pageSize.height, alignment: .top)
                .background(.white)
                .environment(\.colorScheme, .light)
                .arabicLayout()
            context.beginPDFPage(nil)
            ImageRenderer(content: page).render { _, draw in draw(context) }
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }
}

private struct ReportPage: View {
    let hexes: [String]
    let background: String

    /// 보조 글자. 흰 종이에서 7:1 을 넘긴다 — 이 보고서도 시니어가 읽는다.
    private static let sub = Color(white: 0.3)

    private var backgrounds: [String] {
        ["#FFFFFF", "#000000"] + (["#FFFFFF", "#000000"].contains(background) ? [] : [background])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Contrast report").font(.title.weight(.semibold))
            Text(verbatim: "WCAG 2  ·  \(Date().formatted(date: .long, time: .omitted))")
                .foregroundStyle(Self.sub)
            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 8) {
                GridRow {
                    Text("Color")
                    ForEach(backgrounds, id: \.self) { hex in
                        Text(verbatim: "\(hex.colorName) \(hex)")
                    }
                }
                .font(.body.weight(.semibold))
                ForEach(hexes.indices, id: \.self) { i in
                    Divider()
                    GridRow {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(verbatim: hexes[i]).font(.system(.body, design: .monospaced))
                            Text(verbatim: hexes[i].colorName).foregroundStyle(Self.sub)
                        }
                        ForEach(backgrounds, id: \.self) { cell(hexes[i], on: $0) }
                    }
                }
            }
            .font(.body)
        }
        .foregroundStyle(.black)
        .padding(36)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cell(_ hex: String, on background: String) -> some View {
        let ratio = WCAG.contrast(hex: hex, hex: background)
        return HStack(spacing: 8) {
            Text(verbatim: "Aa")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color(hex: hex))
                .frame(width: 34, height: 28)
                .background(Color(hex: background), in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.black.opacity(0.2)))
            VStack(alignment: .leading, spacing: 0) {
                Text(verbatim: String(format: "%.2f:1", ratio))
                Text(ContrastLens.AuditResult.Verdict(ratio: ratio).label)
                    .foregroundStyle(Self.sub)
                    .fixedSize(horizontal: false, vertical: true)
                if WCAG.level(ratio) == .aaa {
                    Text("Easy for older eyes too (7:1)")
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
