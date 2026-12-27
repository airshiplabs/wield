import CoreGraphics
import Testing
@testable import WieldCore

@Suite struct AnnotationPlanTests {
    private let highlight = #"{"kind":"highlight","rect":[0,0,1,1]}"#

    private func plan(_ entries: String, ttl: String = "5") -> AnnotationPlan? {
        AnnotationPlan.parse(#"{"ttl":\#(ttl),"annotations":[\#(entries)]}"#)
    }

    @Test func clipsToCaptureAndFlattensText() throws {
        let result = try #require(plan(#"""
            {"kind":"highlight","rect":[-0.25,0.5,0.75,1]},
            {"kind":"callout","point":[1.1,-1],"label":"  Choose\n\t Export  "},
            {"kind":"arrow","from":[-2,0.25],"to":[3,0.75]},
            {"kind":"badge","point":[0.5,0.5],"label":"1"}
            """#))
        #expect(result.ttl == 5)
        #expect(result.annotations == [
            .highlight(CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)),
            .callout(CGPoint(x: 1, y: 0), "Choose Export"),
            .arrow(from: CGPoint(x: 0, y: 0.25), to: CGPoint(x: 1, y: 0.75)),
            .badge(CGPoint(x: 0.5, y: 0.5), "1"),
        ])
    }

    @Test func quotedPunctuationIsLabelText() throws {
        let result = try #require(plan(#"{"kind":"badge","point":[0,0],"label":"A: \"B,]\""}"#))
        #expect(result.annotations == [.badge(.zero, #"A: "B,]""#)])
    }

    @Test func enforcesBounds() throws {
        let text = String(repeating: "a", count: AnnotationPlan.labelLimit + 1)
        let result = try #require(plan(#"{"kind":"callout","point":[0,0],"label":"\#(text)"}"#, ttl: "999"))
        #expect(result.ttl == AnnotationPlan.maxTTL)
        #expect(result.annotations == [.callout(.zero, TextFlattening.snippet(text, limit: AnnotationPlan.labelLimit))])
        let full = Array(repeating: highlight, count: AnnotationPlan.maxCount).joined(separator: ",")
        #expect(plan(full)?.annotations.count == AnnotationPlan.maxCount)
        #expect(plan(full + "," + highlight) == nil)
        #expect(plan(highlight, ttl: "0.2")?.ttl == 1)
        for ttl in ["0", "-1", "false", "true", "null", #""5""#, "1e400"] {
            #expect(plan(highlight, ttl: ttl) == nil)
        }
    }

    @Test func boundsCombiningMarksWithinOneCharacter() throws {
        let text = "A" + String(repeating: "\u{301}", count: 1_000)
        let result = try #require(plan(#"{"kind":"badge","point":[0,0],"label":"\#(text)"}"#))
        guard case .badge(_, let label) = result.annotations.first else {
            Issue.record("Missing badge")
            return
        }
        #expect(label.unicodeScalars.count <= 320)
    }

    @Test func rejectsAnEntirePlanWithOneInvalidEntry() {
        for invalid in [
            "null", "1", "{}", #"{"kind":"click","point":[0,0]}"#,
            #"{"kind":"highlight","rect":[0,0,1]}"#, #"{"kind":"highlight","rect":[0,0,0,1]}"#,
            #"{"kind":"highlight","rect":[0,0,1,-1]}"#, #"{"kind":"highlight","rect":[2,0,1,1]}"#,
            #"{"kind":"highlight","rect":[true,0,1,1]}"#, #"{"kind":"highlight","rect":[0,0,1,1],"action":"open"}"#,
            #"{"kind":"badge","point":[0,0],"label":""}"#, #"{"kind":"callout","point":[0,0],"label":"\u202E"}"#,
            #"{"kind":"badge","point":[0,0,0],"label":"1"}"#, #"{"kind":"callout","point":[0,0]}"#,
            #"{"kind":"arrow","from":[0,0]}"#, #"{"kind":"arrow","from":[1,0],"to":[2,0]}"#,
            #"{"kind":"arrow","from":[0,0],"to":["1",0]}"#, #"{"kind":"arrow","from":[0,0],"to":[1,1,]}"#,
        ] {
            #expect(plan(highlight + "," + invalid) == nil, "\(invalid)")
        }
    }

    @Test func rejectsInvalidEnvelope() {
        #expect(plan("") == nil)
        for text in ["", "[]", "{}", "not JSON", #"{"annotations":[]}"#,
                     #"{"ttl":2,"ttl":3,"annotations":[\#(highlight)]}"#,
                     #"{"ttl":2,"annotations":[\#(highlight)],"action":"open"}"#,
                     #"{"ttl":2,"annotations":[\#(highlight)]} extra"#,
                     String(repeating: " ", count: 65_536) + #"{"ttl":2,"annotations":[\#(highlight)]}"#] {
            #expect(AnnotationPlan.parse(text) == nil)
        }
    }
}
