import Foundation
import Testing
@testable import WieldCore

@Suite struct OCRMergeTests {
    private let box = CGRect(x: 0.25, y: 0.125, width: 0.5, height: 0.25)
    private let top = CGRect(x: 0.25, y: 0.625, width: 0.5, height: 0.25)

    @Test func flipsOnceAndExcludesAnyOverlap() {
        let token = OCRMerge.Token(text: "Save", rect: box)
        #expect(OCRMerge.merge([token], axLabels: [], secureRects: []) == [.init(text: "Save", rect: top)])
        for mask in [top, top.offsetBy(dx: 0.4999, dy: 0), top.offsetBy(dx: 0, dy: -0.2499), .null, .zero] {
            #expect(OCRMerge.merge([token], axLabels: [], secureRects: [mask]).isEmpty)
        }
        #expect(OCRMerge.merge([token], axLabels: [], secureRects: [box]).count == 1)
    }

    @Test func rejectsInvalidGeometryAndDuplicates() {
        let tokens = [OCRMerge.Token(text: "  Save\nFile", rect: box), .init(text: "Save file", rect: box),
                      .init(text: "Go", rect: box), .init(text: "GO", rect: box),
                      .init(text: " ", rect: box), .init(text: "Void", rect: .zero),
                      .init(text: "Outside", rect: box.offsetBy(dx: 1, dy: 0)),
                      .init(text: "Bad", rect: CGRect(x: CGFloat.nan, y: 0, width: 1, height: 1))]
        #expect(OCRMerge.merge(tokens, axLabels: ["save FILE"], secureRects: []) == [.init(text: "Go", rect: top)])
    }
}
