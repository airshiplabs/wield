import CoreGraphics
import Foundation
import Testing
@testable import WieldCore

extension StepRiskTests {
    static let pageOne = "https://mail.example.com/inbox"
    static let pageTwo = "https://keypad.example.net/pay"

    /// A digit key on a web page: a click there has no list word, and the page sees it.
    static func webKey(_ page: String?) -> StepTarget {
        StepTarget(
            appPID: editorPID, appName: "Editor", kind: .button, label: "4", isSecure: false, takesText: false, frame: spot,
            place: .web(page: page)
        )
    }

    static func webButton(_ label: String, on page: String?) -> StepTarget {
        StepTarget(
            appPID: editorPID, appName: "Editor", kind: .button, label: label, isSecure: false, takesText: false, frame: spot,
            place: .web(page: page)
        )
    }

    static let pageGrant = "Approve lets Wield click, scroll, and press keys on this page for up to 10 steps or 5 minutes."

    static func pageAsk(_ host: String, grants page: String) -> RiskRow.Expected {
        .verdict(.ask(reason: "The web page at \(host) can see each click, scroll, and key. \(pageGrant)", grants: .page(page)))
    }

    static let unnamedPageAsk = RiskRow.Expected.verdict(.ask(
        reason: "Wield cannot read this web page's address, and the page can see each click, scroll, and key. Approve covers only this step."
    ))

    static let scroll = ActionStep.scroll(at: point, lines: 5)
    /// A web page whose element Accessibility could not read: no frame.
    static let unreadableOnPage = StepTarget.unread(appPID: editorPID, appName: "Editor")
    static let tab = ActionStep.key(.tab, modifiers: [])
    static let longHost = "a-very-long-host-name-that-a-page-could-pick-to-fill-the-ask.example.com"

    /// A page sees every click, scroll, and key on it, so the first one on each page in a task
    /// asks. Approve on that ask covers the page; no other ask, mark, or text does.
    static let webPageRows: [RiskRow] = [
        RiskRow("a click on an unapproved page asks and names its host", click, at: webKey(pageOne),
                gives: pageAsk("mail.example.com", grants: pageOne)),
        RiskRow("a press on an unapproved page asks", .press(control: 1), at: webKey(pageOne),
                gives: pageAsk("mail.example.com", grants: pageOne)),
        RiskRow("a scroll on an unapproved page asks", scroll, at: webKey(pageOne),
                gives: pageAsk("mail.example.com", grants: pageOne)),
        RiskRow("a tab while a field of an unapproved page has the keyboard asks", tab, at: webSearch,
                gives: pageAsk("mail.example.com", grants: pageOne)),
        RiskRow("a down arrow on an unapproved page asks", .key(.down, modifiers: []), at: webSearch,
                gives: pageAsk("mail.example.com", grants: pageOne)),
        RiskRow("a look on an unapproved page runs", .look, at: webKey(pageOne), gives: .verdict(.run)),
        RiskRow("a click on an approved page runs", click, at: webKey(pageOne), approvedPages: [pageOne], gives: .verdict(.run)),
        RiskRow("a press on an approved page runs", .press(control: 1), at: webKey(pageOne), approvedPages: [pageOne],
                gives: .verdict(.run)),
        RiskRow("a scroll on an approved page runs", scroll, at: webKey(pageOne), approvedPages: [pageOne], gives: .verdict(.run)),
        RiskRow("a tab on an approved page runs", tab, at: webSearch, approvedPages: [pageOne], gives: .verdict(.run)),
        RiskRow("a click on a second page asks though the first is approved", click, at: webKey(pageTwo),
                approvedPages: [pageOne], gives: pageAsk("keypad.example.net", grants: pageTwo)),
        RiskRow("a scroll on a second page asks though the first is approved", scroll, at: webKey(pageTwo),
                approvedPages: [pageOne], gives: pageAsk("keypad.example.net", grants: pageTwo)),
        RiskRow("a click on a page whose address Wield cannot read asks, after any approval", click, at: webKey(nil),
                approvedPages: [pageOne, pageTwo], gives: unnamedPageAsk),
        RiskRow("a scroll on an empty address asks, though an empty address was approved", scroll, at: webKey(""),
                approvedPages: [""], gives: unnamedPageAsk),
        RiskRow("a key on about:blank asks, though about:blank was approved", tab, at: web("Search", page: "about:blank"),
                approvedPages: ["about:blank"], gives: unnamedPageAsk),
        RiskRow("a click in an about:srcdoc frame asks, though about:srcdoc was approved", click, at: webKey("about:srcdoc"),
                approvedPages: ["about:srcdoc"], gives: unnamedPageAsk),
        RiskRow("on an approved page, a click on the button Send still asks as a send", click,
                at: webButton("Send", on: pageOne), approvedPages: [pageOne],
                gives: .verdict(.ask(reason: "The button \"Send\" can send or submit something."))),
        RiskRow("on an unapproved page, the button Send asks as a send and grants no page", click,
                at: webButton("Send", on: pageOne),
                gives: .verdict(.ask(reason: "The button \"Send\" can send or submit something."))),
        RiskRow("on an approved page, a button click after Wield typed still asks", click, at: webButton("Details", on: pageOne),
                after: [RiskRow.Taken(step: typeAt, target: webSearch)], approvedPages: [pageOne],
                gives: .verdict(.ask(reason: formChangedAsk))),
        RiskRow("on an approved page, a return key still asks as a key that can send", .key(.return, modifiers: []),
                at: webSearch, approvedPages: [pageOne], gives: .asks(endingWith: keyAsk)),
        RiskRow("on an unapproved page, a click the model marked shows Wield's page reason and grants no page", click,
                at: webKey(pageOne), marked: true,
                gives: .verdict(.ask(
                    reason: "The web page at mail.example.com can see each click, scroll, and key. Approve covers only this step."
                ))),
        RiskRow("on an approved page, the first typeAt into a field still asks as a web field", typeAt, at: webSearch,
                approvedPages: [pageOne], gives: webAsk("Q3 plan")),
        RiskRow("a click on a page with no host asks and grants that page", click, at: webKey("file:///Users/ana/page.html"),
                gives: .verdict(.ask(
                    reason: "This web page can see each click, scroll, and key. \(pageGrant)", grants: .page("file:///Users/ana/page.html")
                ))),
        RiskRow("the ask cuts a long host to 48 characters from its start, so its end shows", click, at: webKey("https://\(longHost)/"),
                gives: pageAsk("\u{2026}t-a-page-could-pick-to-fill-the-ask.example.com", grants: "https://\(longHost)/")),
        RiskRow("the ask shows the site a long host belongs to, not the name it starts with", click,
                at: webKey("https://accounts.google.com.session-verify-login-secure.example/"),
                gives: pageAsk(
                    "\u{2026}.google.com.session-verify-login-secure.example",
                    grants: "https://accounts.google.com.session-verify-login-secure.example/"
                )),
        RiskRow("on an approved page, a scroll where Accessibility found no element still asks", scroll,
                at: unreadableOnPage, approvedPages: [pageOne],
                gives: .verdict(.ask(reason: "Wield cannot tell what is at 412, 300 in Editor."))),
        RiskRow("on an approved page, a tab while Wield cannot read the focused element still asks", tab,
                at: unreadableOnPage, approvedPages: [pageOne],
                gives: .verdict(.ask(reason: "Wield cannot tell what has the keyboard in Editor."))),
        RiskRow("a click on the button Details outside a web area runs", click, at: next, gives: .verdict(.run)),
        RiskRow("a scroll outside a web area runs", scroll, at: textArea, gives: .verdict(.run)),
        RiskRow("a tab outside a web area runs", tab, at: textArea, gives: .verdict(.run)),
        RiskRow("a click on another app's page asks as another app", click,
                at: StepTarget(appPID: 502, appName: "Viewer", kind: .button, label: "4", isSecure: false, takesText: false,
                               frame: spot, place: .web(page: pageOne)),
                approvedPages: [pageOne], gives: .verdict(.ask(reason: notShownAsk("Viewer")))),
    ]

    @Test(arguments: webPageRows)
    func theFirstClickScrollOrKeyOnEachWebPageAsks(_ row: RiskRow) {
        theFirstMatchingRuleDecidesEachStep(row)
    }

    @Test func aPageIsItsAddressWithoutTheFragment() throws {
        let url = try #require(URL(string: "https://mail.example.com/inbox?folder=2#message-7"))
        #expect(StepTarget.page(from: url) == "https://mail.example.com/inbox?folder=2")
    }

    @Test func aTargetOnAnotherPageIsAnotherTarget() {
        #expect(Self.web("Search", page: Self.pageOne) != Self.web("Search", page: Self.pageTwo))
    }
}
