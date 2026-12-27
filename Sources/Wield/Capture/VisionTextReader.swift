import Vision
import WieldCore

enum VisionTextReader {
    enum Policy { case automatic, always }

    static func read(_ window: RedactedWindow, controls: [WindowScan.Control], policy: Policy) throws -> [OCRMerge.Token] {
        dispatchPrecondition(condition: .notOnQueue(.main))
        guard policy == .always || controls.count < 5 else { return [] }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .fast
        request.usesLanguageCorrection = true
        try VNImageRequestHandler(cgImage: window.image).perform([request])
        let tokens = (request.results ?? []).compactMap { observation -> OCRMerge.Token? in
            guard let text = observation.topCandidates(1).first?.string else { return nil }
            return .init(text: text, rect: observation.boundingBox)
        }
        return OCRMerge.merge(tokens, axLabels: controls.compactMap { $0.point.label }, secureRects: window.normalizedMasks)
    }
}

struct WindowGrounding: Sendable {
    let scan: WindowScan
    let picture: ScreenPicture
    let text: [OCRMerge.Token]

    func context() -> PointContext {
        PointContext(appName: scan.appName, text: text.map(\.text).joined(separator: "\n"), picture: picture,
                     actions: .element(text: .readOnly, controls: scan.controls.map(\.point), listCut: scan.truncated))
    }
}

extension ElementReader {
    func groundActiveWindow(ocr: VisionTextReader.Policy = .automatic) async throws -> WindowGrounding? {
        guard let scan = await captureActiveWindow(),
              let image = await Screenshotter.captureWindowPicture(for: scan, secureRects: scan.secureRects, reader: self),
              let picture = SetOfMarksRenderer.picture(image, controls: scan.controls) else { return nil }
        let tokens = try VisionTextReader.read(image, controls: scan.controls, policy: ocr)
        guard await stillCurrent(scan) else { return nil }
        return WindowGrounding(scan: scan, picture: picture, text: tokens)
    }
}
