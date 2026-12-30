#if WIELD_TEST_HOOKS
import AppKit
import CoreText
import WieldCore

enum BenchProbe {
    enum Failure: Error { case canvas, rendering, recognition }

    private static func milliseconds(_ elapsed: Duration) -> Double {
        Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
    }

    static func run() throws -> [String: [Double]] {
        let bounds = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let field = CGRect(x: 80, y: 10, width: 480, height: 32)
        guard let context = RedactedWindow.bitmap(1440, 900) else { throw Failure.canvas }
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(bounds)
        for index in 0..<24 {
            let text = index == 0 ? "Hidden Sample" : "Forest Trail \(index)"
            let line = NSAttributedString(string: text, attributes: [
                .font: CTFontCreateWithName("Helvetica" as CFString, 26, nil),
                .foregroundColor: CGColor(gray: 0, alpha: 1),
            ])
            context.textPosition = CGPoint(x: 96, y: 866 - index * 36)
            CTLineDraw(CTLineCreateWithAttributedString(line), context)
        }
        guard let image = context.makeImage() else { throw Failure.canvas }
        let marks = (1...20).map { index in
            WindowScan.Control(point: .init(id: index, kind: .button, label: "Button \(index)"),
                               rect: CGRect(x: 0.02, y: Double(index) * 0.04, width: 0.04, height: 0.03))
        }
        var ocr = [Double]()
        var total = [Double]()
        for index in 0..<12 {
            try autoreleasepool {
                let start = ContinuousClock.now
                guard let safe = Screenshotter.maskFixture(image, bounds: bounds, secureRects: [field]),
                      let picture = SetOfMarksRenderer.picture(safe, controls: marks),
                      !picture.png.isEmpty else { throw Failure.rendering }
                let read = ContinuousClock.now
                let tokens = try VisionTextReader.read(safe, controls: marks, policy: .always)
                let end = ContinuousClock.now
                let text = tokens.map(\.text).joined(separator: " ").lowercased()
                guard text.contains("forest trail"), !text.contains("hidden"), !text.contains("sample"),
                      tokens.allSatisfy({ !safe.normalizedMasks.contains(where: $0.rect.intersects) })
                else { throw Failure.recognition }
                if index >= 2 {
                    ocr.append(milliseconds(end - read))
                    total.append(milliseconds(end - start))
                }
            }
        }
        return ["Vision OCR": ocr, "Mask + marks + OCR": total]
    }
}
#endif
