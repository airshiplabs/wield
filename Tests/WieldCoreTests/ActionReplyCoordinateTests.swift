import Foundation
import Testing
@testable import WieldCore

struct CoordinateRow: Sendable, CustomTestStringConvertible {
    enum Outcome: Sendable, Equatable {
        case plan(ActionPlan)
        case error(ActionReplyError)
        case malformed
        case otherError(String)
        case text(String?)
        case point(CGPoint?)
    }

    let testDescription: String
    let expected: Outcome
    let act: @Sendable () -> Outcome

    static func reply(_ description: String, _ reply: String, scope: ActionScope?, picture: ScreenPicture?, gives expected: Outcome) -> CoordinateRow {
        CoordinateRow(testDescription: description, expected: expected) {
            do {
                return .plan(try ActionReply.plan(in: reply, scope: scope, picture: picture))
            } catch let error as ActionReplyError {
                return .error(error)
            } catch {
                return .otherError("\(error)")
            }
        }
    }

    static func list(_ description: String, _ list: String, scope: ActionScope?, picture: ScreenPicture?, gives expected: Outcome) -> CoordinateRow {
        reply(description, "<wield_actions>\(list)</wield_actions>", scope: scope, picture: picture, gives: expected)
    }

    /// For rows whose `.malformed` detail the design leaves open: any detail matches.
    static func malformed(_ description: String, _ list: String, scope: ActionScope?, picture: ScreenPicture?) -> CoordinateRow {
        CoordinateRow(testDescription: description, expected: .malformed) {
            do {
                return .plan(try ActionReply.plan(in: "<wield_actions>\(list)</wield_actions>", scope: scope, picture: picture))
            } catch ActionReplyError.malformed {
                return .malformed
            } catch let error as ActionReplyError {
                return .error(error)
            } catch {
                return .otherError("\(error)")
            }
        }
    }

    static func text(_ description: String, of error: ActionReplyError, is expected: String) -> CoordinateRow {
        CoordinateRow(testDescription: description, expected: .text(expected)) { .text(error.errorDescription) }
    }

    static func screenPoint(_ description: String, in picture: ScreenPicture, x: Double, y: Double, gives expected: CGPoint?) -> CoordinateRow {
        CoordinateRow(testDescription: description, expected: .point(expected)) { .point(picture.screenPoint(x: x, y: y)) }
    }

    static func plan(_ steps: [ActionStep], marked: Set<Int> = [], finishes: Bool = false) -> Outcome {
        .plan(ActionPlan(steps: steps, markedByModel: marked, finishesTask: finishes))
    }
}

extension ActionReplyTests {
    // 200 by 100 pixels showing the 200 by 100 point rect at x 300, y 400: one pixel per point.
    static let picture = ScreenPicture(
        png: Data(), pixelWidth: 200, pixelHeight: 100,
        topLeftRect: CGRect(x: 300, y: 400, width: 200, height: 100), coverage: .pointedArea
    )
    // The same rect at two pixels per point.
    static let retina = ScreenPicture(
        png: Data(), pixelWidth: 400, pixelHeight: 200,
        topLeftRect: CGRect(x: 300, y: 400, width: 200, height: 100), coverage: .pointedArea
    )
    // A display left of and above the main one.
    static let negativeOrigin = ScreenPicture(
        png: Data(), pixelWidth: 200, pixelHeight: 100,
        topLeftRect: CGRect(x: -1440, y: -200, width: 200, height: 100), coverage: .pointedArea
    )
    static let onePixel = ScreenPicture(
        png: Data(), pixelWidth: 1, pixelHeight: 1,
        topLeftRect: CGRect(x: 50, y: 60, width: 1, height: 1), coverage: .pointedArea
    )
    static let element = ActionScope.element(text: .readOnly, controls: [], listCut: false)
    static let regionReason = "a dragged area holds no single element"
    static let region = ActionScope.unavailable(reason: regionReason)
    static let form = ActionScope.element(
        text: .replaceable,
        controls: [PointControl(id: 1, kind: .textField, label: "Subject"), PointControl(id: 2, kind: .button, label: "Send")],
        listCut: false
    )
    static let click = #"{"action":"click","x":0,"y":0}"#
    static let rectOrigin = ActionStep.click(at: CGPoint(x: 300, y: 400))

    static let clickRows: [CoordinateRow] = [
        .list("x 0 and y 0 map to the rect origin", #"[{"action":"click","x":0,"y":0}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([.click(at: CGPoint(x: 300, y: 400))])),
        .list("x pixelWidth - 1 and y pixelHeight - 1 map inside the rect", #"[{"action":"click","x":199,"y":99}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([.click(at: CGPoint(x: 499, y: 499))])),
        .list("a 2x picture maps a pixel to half its value past the rect origin", #"[{"action":"click","x":100,"y":50}]"#,
              scope: element, picture: retina, gives: CoordinateRow.plan([.click(at: CGPoint(x: 350, y: 425))])),
        .list("a rect with a negative origin maps past that origin", #"[{"action":"click","x":50,"y":20}]"#,
              scope: element, picture: negativeOrigin, gives: CoordinateRow.plan([.click(at: CGPoint(x: -1390, y: -180))])),
        .list("x equal to pixelWidth points outside, and the error names the step", #"[{"action":"click","x":0,"y":0},{"action":"click","x":200,"y":0}]"#,
              scope: element, picture: picture, gives: .error(.outsidePicture(step: 2))),
        .list("x of -1 points outside", #"[{"action":"click","x":-1,"y":0}]"#,
              scope: element, picture: picture, gives: .error(.outsidePicture(step: 1))),
        .list("y equal to pixelHeight points outside", #"[{"action":"click","x":0,"y":100}]"#,
              scope: element, picture: picture, gives: .error(.outsidePicture(step: 1))),
        .list("y of -1 points outside", #"[{"action":"click","x":0,"y":-1}]"#,
              scope: element, picture: picture, gives: .error(.outsidePicture(step: 1))),
        .screenPoint("a non-finite x maps to no screen point", in: picture, x: .infinity, y: 0, gives: nil),
        .screenPoint("a non-finite y maps to no screen point", in: picture, x: 0, y: .nan, gives: nil),
        .list("a 1 by 1 picture takes x 0, y 0", #"[{"action":"click","x":0,"y":0}]"#,
              scope: element, picture: onePixel, gives: CoordinateRow.plan([.click(at: CGPoint(x: 50, y: 60))])),
        .list("a 1 by 1 picture refuses x 1", #"[{"action":"click","x":1,"y":0}]"#,
              scope: element, picture: onePixel, gives: .error(.outsidePicture(step: 1))),
        .list("a 1 by 1 picture refuses y 1", #"[{"action":"click","x":0,"y":1}]"#,
              scope: element, picture: onePixel, gives: .error(.outsidePicture(step: 1))),
        .list("a click with no picture throws noPicture", #"[{"action":"click","x":0,"y":0}]"#,
              scope: element, picture: nil, gives: .error(.noPicture)),
        .text("the noPicture text names Screen Recording", of: .noPicture,
              is: "Wield has no screenshot to place this step on. Screen Recording must be on, and the connection must accept images."),
        .malformed("a string x is malformed", #"[{"action":"click","x":"100","y":50}]"#, scope: element, picture: picture),
        .malformed("a consequential that is not a Boolean is malformed", #"[{"action":"click","x":1,"y":1,"consequential":"true"}]"#,
                   scope: element, picture: picture),
        .list("consequential true marks that step's index", #"[{"action":"click","x":0,"y":0},{"action":"click","x":1,"y":1,"consequential":true}]"#,
              scope: element, picture: picture,
              gives: CoordinateRow.plan([.click(at: CGPoint(x: 300, y: 400)), .click(at: CGPoint(x: 301, y: 401))], marked: [1])),
        .list("an unknown action throws unknownAction", #"[{"action":"drag","x":1,"y":1}]"#,
              scope: element, picture: picture, gives: .error(.unknownAction("drag"))),
        .list("10 clicks parse", "[" + Array(repeating: click, count: 10).joined(separator: ",") + "]",
              scope: element, picture: picture, gives: CoordinateRow.plan(Array(repeating: rectOrigin, count: 10))),
        .list("11 clicks throw tooManySteps", "[" + Array(repeating: click, count: 11).joined(separator: ",") + "]",
              scope: element, picture: picture, gives: .error(.tooManySteps)),
        .reply("a reply with no block finishes the task with no steps", "The button is blue now.",
               scope: element, picture: picture, gives: CoordinateRow.plan([], finishes: true)),
        .list("an empty list finishes the task with no steps", "[]",
              scope: element, picture: picture, gives: CoordinateRow.plan([], finishes: true)),
        .list("a click with no scope cannot act", #"[{"action":"click","x":0,"y":0}]"#,
              scope: nil, picture: picture, gives: .error(.cannotAct(reason: "you did not point at anything. Point at the element first"))),
    ]

    static let lookAndDoneRows: [CoordinateRow] = [
        .list("a lone done finishes the task with no scope and no picture", #"[{"action":"done"}]"#,
              scope: nil, picture: nil, gives: CoordinateRow.plan([], finishes: true)),
        .list("a lone done finishes the task under an element scope", #"[{"action":"done"}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([], finishes: true)),
        .list("a lone done finishes the task under a dragged region", #"[{"action":"done"}]"#,
              scope: region, picture: picture, gives: CoordinateRow.plan([], finishes: true)),
        .list("a lone done needs no picture", #"[{"action":"done"}]"#,
              scope: element, picture: nil, gives: CoordinateRow.plan([], finishes: true)),
        .list("a click, then done, finishes the task with one step", #"[{"action":"click","x":0,"y":0},{"action":"done"}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([rectOrigin], finishes: true)),
        .list("10 steps plus done parse", "[" + Array(repeating: click, count: 10).joined(separator: ",") + #",{"action":"done"}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan(Array(repeating: rectOrigin, count: 10), finishes: true)),
        .list("done before the end is malformed", #"[{"action":"done"},{"action":"click","x":0,"y":0}]"#,
              scope: element, picture: picture, gives: .error(.malformed("done must be the last step"))),
        .list("a click, then look, parses", #"[{"action":"click","x":0,"y":0},{"action":"look"}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([rectOrigin, .look])),
        .list("look, then a click, is malformed", #"[{"action":"look"},{"action":"click","x":0,"y":0}]"#,
              scope: element, picture: picture, gives: .error(.malformed("look must be the last step"))),
        .list("look, then done, is malformed", #"[{"action":"look"},{"action":"done"}]"#,
              scope: element, picture: picture, gives: .error(.malformed("look must be the last step"))),
        .list("look with no picture throws noPicture", #"[{"action":"look"}]"#,
              scope: element, picture: nil, gives: .error(.noPicture)),
    ]

    static let regionRows: [CoordinateRow] = [
        .list("a replace under a dragged region says why it cannot run", #"[{"action":"replace","text":"Hi"}]"#,
              scope: region, picture: picture, gives: .error(.elementStepUnavailable(reason: regionReason))),
        .list("a press under a dragged region says why it cannot run", #"[{"action":"press","control":1}]"#,
              scope: region, picture: picture, gives: .error(.elementStepUnavailable(reason: regionReason))),
        .list("a type with a control under a dragged region says why it cannot run", #"[{"action":"type","text":"Hi","control":1}]"#,
              scope: region, picture: picture, gives: .error(.elementStepUnavailable(reason: regionReason))),
        .text("the elementStepUnavailable text holds the reason", of: .elementStepUnavailable(reason: regionReason),
              is: "Wield cannot use replace, press, or type with a control here: a dragged area holds no single element."),
        .list("a click under a dragged region parses", #"[{"action":"click","x":0,"y":0}]"#,
              scope: region, picture: picture, gives: CoordinateRow.plan([rectOrigin])),
    ]

    static let typeAtRows: [CoordinateRow] = [
        .list("a coordinate type of 1 character parses", #"[{"action":"type","text":"a","x":10,"y":20}]"#,
              scope: form, picture: picture, gives: CoordinateRow.plan([.typeAt(text: "a", at: CGPoint(x: 310, y: 420))])),
        .list("a coordinate type of 1,000 characters parses",
              #"[{"action":"type","text":""# + String(repeating: "a", count: 1_000) + #"","x":10,"y":20}]"#,
              scope: form, picture: picture,
              gives: CoordinateRow.plan([.typeAt(text: String(repeating: "a", count: 1_000), at: CGPoint(x: 310, y: 420))])),
        .list("a coordinate type of 1,001 characters throws typedTextTooLong",
              #"[{"action":"type","text":""# + String(repeating: "a", count: 1_001) + #"","x":10,"y":20}]"#,
              scope: form, picture: picture, gives: .error(.typedTextTooLong(step: 1))),
        .list("a coordinate type with empty text throws missingText", #"[{"action":"type","text":"","x":10,"y":20}]"#,
              scope: form, picture: picture, gives: .error(.missingText(step: 1))),
        .malformed("a type with a control and x and y is malformed", #"[{"action":"type","text":"Hi","control":1,"x":10,"y":20}]"#,
                   scope: form, picture: picture),
        .malformed("a type with x and no y is malformed", #"[{"action":"type","text":"Hi","x":10}]"#,
                   scope: form, picture: picture),
        .list("a coordinate type outside the picture throws outsidePicture", #"[{"action":"type","text":"Hi","x":200,"y":20}]"#,
              scope: form, picture: picture, gives: .error(.outsidePicture(step: 1))),
        .list("a coordinate type with no picture throws noPicture", #"[{"action":"type","text":"Hi","x":10,"y":20}]"#,
              scope: form, picture: nil, gives: .error(.noPicture)),
    ]

    static let keyNames: [(String, ActionKey)] = [
        ("return", .return), ("tab", .tab), ("delete", .delete), ("forwardDelete", .forwardDelete), ("space", .space),
        ("up", .up), ("down", .down), ("left", .left), ("right", .right),
        ("pageUp", .pageUp), ("pageDown", .pageDown), ("home", .home), ("end", .end),
    ]

    static let keyAndScrollRows: [CoordinateRow] = keyNames.map { name, key in
        .list("the key \(name) parses with no modifiers", #"[{"action":"key","key":""# + name + #""}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([.key(key, modifiers: [])]))
    } + keyNames.map { name, key in
        .list("the key \(name) parses with all four modifiers",
              #"[{"action":"key","key":""# + name + #"","modifiers":["shift","command","option","control"]}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([.key(key, modifiers: [.shift, .command, .option, .control])]))
    } + [
        .list("an unknown key throws unknownKey", #"[{"action":"key","key":"f5"}]"#,
              scope: element, picture: picture, gives: .error(.unknownKey("f5"))),
        .list("escape throws unknownKey", #"[{"action":"key","key":"escape"}]"#,
              scope: element, picture: picture, gives: .error(.unknownKey("escape"))),
        .malformed("an unknown modifier is malformed", #"[{"action":"key","key":"tab","modifiers":["fn"]}]"#,
                   scope: element, picture: picture),
        .list("a key with no picture throws noPicture", #"[{"action":"key","key":"tab"}]"#,
              scope: element, picture: nil, gives: .error(.noPicture)),
        .list("a scroll down of 1 line parses as 1 line", #"[{"action":"scroll","x":10,"y":20,"direction":"down","amount":1}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([.scroll(at: CGPoint(x: 310, y: 420), lines: 1)])),
        .list("a scroll up of 25 lines parses as -25 lines", #"[{"action":"scroll","x":10,"y":20,"direction":"up","amount":25}]"#,
              scope: element, picture: picture, gives: CoordinateRow.plan([.scroll(at: CGPoint(x: 310, y: 420), lines: -25)])),
        .malformed("a scroll of 0 lines is malformed", #"[{"action":"scroll","x":10,"y":20,"direction":"down","amount":0}]"#,
                   scope: element, picture: picture),
        .malformed("a scroll of 26 lines is malformed", #"[{"action":"scroll","x":10,"y":20,"direction":"down","amount":26}]"#,
                   scope: element, picture: picture),
        .malformed("a scroll of 2.5 lines is malformed", #"[{"action":"scroll","x":10,"y":20,"direction":"down","amount":2.5}]"#,
                   scope: element, picture: picture),
        .malformed("a scroll of 1e20 lines is malformed, not a crash", #"[{"action":"scroll","x":10,"y":20,"direction":"down","amount":1e20}]"#,
                   scope: element, picture: picture),
        .malformed("a scroll of -1e20 lines is malformed, not a crash", #"[{"action":"scroll","x":10,"y":20,"direction":"down","amount":-1e20}]"#,
                   scope: element, picture: picture),
        .list("a scroll outside the picture throws outsidePicture", #"[{"action":"scroll","x":10,"y":100,"direction":"down","amount":3}]"#,
              scope: element, picture: picture, gives: .error(.outsidePicture(step: 1))),
    ]

    @Test(arguments: clickRows + lookAndDoneRows + regionRows + typeAtRows + keyAndScrollRows)
    func coordinateStepsBecomeScreenPointsOrSayWhyNot(_ row: CoordinateRow) {
        #expect(row.act() == row.expected)
    }
}
