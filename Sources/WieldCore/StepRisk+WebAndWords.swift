import Foundation

extension StepRisk {
    /// One entry of the word list: a word, or a phrase of words in order. A label word matches
    /// an entry word when it starts with it, or, for a `whole` entry, when it is that word, so
    /// "Bid" asks and "Bidirectional" does not. `unlessNext` names the label words that, right
    /// after the entry, make it a harmless label: "Sign in" signs nothing. With `afterPrefix`,
    /// the label word where the match starts must start with "re" or "un", and the rest of it
    /// must match the entry word, so "Repost" and "Unsend" match, and "Reply" and "Unread" match
    /// nothing.
    private struct Entry {
        let parts: [Substring]
        let whole: Bool
        let unlessNext: Set<Substring>

        static func prefix(_ phrase: String) -> Entry {
            Entry(parts: phrase.split(separator: " "), whole: false, unlessNext: [])
        }

        static func word(_ word: String, unlessNext: Set<Substring> = []) -> Entry {
            Entry(parts: [Substring(word)], whole: true, unlessNext: unlessNext)
        }

        var text: String { parts.joined(separator: " ") }

        func matches(_ words: [Substring], at start: Int, afterPrefix: Bool) -> Bool {
            let end = start + parts.count
            guard end <= words.count else { return false }
            var labelWords = Array(words[start..<end])
            if afterPrefix {
                guard let first = labelWords.first, first.count > 2, first.hasPrefix("re") || first.hasPrefix("un") else { return false }
                labelWords[0] = first.dropFirst(2)
            }
            let partsMatch = zip(labelWords, parts).allSatisfy { word, part in whole ? word == part : word.hasPrefix(part) }
            return partsMatch && !(end < words.count && unlessNext.contains(words[end]))
        }
    }

    /// Apostrophes, Unicode format characters, and accents are dropped from a label first, so
    /// "Don't Save" reads as "dont save", a zero-width space cannot split "Send" in two, and a
    /// combining accent cannot hide it.
    private static let outcomes: [(outcome: String, entries: [Entry])] = [
        (
            "send or submit something",
            ["send", "submit", "post", "publish", "share", "merge", "upload"].map(Entry.prefix)
                + ["report", "forward", "tweet", "deploy", "promote"].map { .word($0) }
        ),
        ("delete something",
         ["delete", "remove", "trash", "erase", "discard", "clear", "empty", "dont save", "replace", "overwrite", "reset", "revert",
          "restore", "wipe", "destroy", "purge", "terminate", "roll back", "rollback"]
             .map(Entry.prefix)),
        ("buy or pay", ["buy", "purchase", "pay", "order", "checkout", "check out", "subscribe", "donate", "transfer"].map(Entry.prefix)),
        ("trade or move money", [.prefix("sell"), .prefix("withdraw"), .word("trade"), .word("bid")]),
        (
            "decide or sign something for you",
            [.prefix("approve"), .prefix("reject"), .prefix("decline"), .word("sign", unlessNext: ["in", "into", "out"])]
        ),
        ("book or reserve something", [.prefix("reserve"), .word("book")]),
        ("call someone or join something", [.word("call"), .word("join")]),
        ("change who can see or use something", [.word("public"), .prefix("make private"), .word("grant"), .prefix("invite"), .prefix("revoke")]),
        (
            "change your Mac or an account",
            [.prefix("unsubscribe"), .prefix("cancel subscription"), .prefix("shut down"), .prefix("restart"), .prefix("install"),
             .prefix("uninstall"), .prefix("log out"), .prefix("logout"),
             .prefix("log off"), .prefix("logoff"), .prefix("sign out"), .prefix("signout"), .word("disconnect"),
             .prefix("deactivate"), .prefix("close account"), .word("leave")]
        ),
    ]

    /// Words that agree to something without saying what. They name the outcome only when no
    /// word in `outcomes` does, so "Yes, delete it" can delete something.
    private static let confirmations: [(outcome: String, entries: [Entry])] = [
        ("confirm something",
         ["confirm", "authorize", "authorise", "ok", "yes", "allow", "accept", "agree", "proceed", "execute", "finalize"].map(Entry.prefix)
            + ["continue", "next", "done"].map { Entry.word($0) }),
    ]

    /// The words and phrases that make a labeled control's click ask.
    public static let words: [String] = (outcomes + confirmations).flatMap { $0.entries.map(\.text) }

    /// The positive rule, after every other rule: a step that acts runs only at a target Wield
    /// read and placed, outside any web area or on a page or in a field the user approved.
    static func placeAsk(
        for step: ActionStep, target: StepTarget?, approvedWebFields: [WebField], approvedPages: Set<String>
    ) -> Ask? {
        guard let target, target.place != .unread else { return Ask(reason: unreadReason(for: step, target: target)) }
        guard case let .web(page) = target.place else { return nil }
        switch step {
        case .openApp, .focusApp, .menu, .windowLayout, .annotate, .look: return nil
        case .click, .press, .scroll, .key: return pageAsk(page: page, approvedPages: approvedPages)
        case let .replace(text), let .type(text, _), let .typeAt(text, _): return fieldAsk(text: text, target: target, approvedWebFields: approvedWebFields)
        }
    }

    /// Rule 5a for web fields: a web page reads a field on every input event, so the first
    /// step in a task that enters text into a web field asks. Only Approve on this ask lets
    /// later text into that field run. A field on a page whose address Wield cannot name is
    /// never approved.
    private static func fieldAsk(text: String, target: StepTarget, approvedWebFields: [WebField]) -> Ask? {
        let reason = "The field is in a web page, and the page can read \"\(shown(text))\" as soon as Wield enters it."
        guard let field = target.webField else { return Ask(reason: "\(reason) \(onlyThisStep)") }
        if approvedWebFields.contains(field) { return nil }
        return Ask(reason: reason, grant: .field(field))
    }

    static let fieldGrant = "Approve also covers later text into this field for up to 10 steps or 5 minutes."

    static func shown(_ text: String) -> String {
        TextFlattening.snippet(text, limit: PointControl.labelLimit)
    }

    /// Rule 7: a web page sees each click, scroll, and key on it, and can learn from them what
    /// the model sees. So in a task, the first such step on each page asks, and only Approve
    /// on this ask lets later ones on the page run. A page whose address Wield cannot read is
    /// never approved, so each step there asks.
    private static func pageAsk(page: String?, approvedPages: Set<String>) -> Ask? {
        guard let page = approvable(page) else {
            return Ask(reason: "Wield cannot read this web page's address, and \(pageSees) \(onlyThisStep)")
        }
        if approvedPages.contains(page) { return nil }
        let named = URL(string: page)?.host().map { "The web page at \(shownHost($0))" }
        return Ask(reason: "\(named ?? "This web page") can see each click, scroll, and key.", grant: .page(page))
    }

    /// A host cut to `PointControl.labelLimit` characters from its start, because its end names
    /// the site that owns it: "accounts.google.com.example" belongs to example.
    static func shownHost(_ host: String) -> String {
        guard host.count > PointControl.labelLimit else { return host }
        return "\u{2026}" + host.suffix(PointControl.labelLimit - 1)
    }

    private static let pageSees = "the page can see each click, scroll, and key."
    static let pageGrant = "Approve lets Wield click, scroll, and press keys on this page for up to 10 steps or 5 minutes."

    /// The page an approval can name: an address with a scheme other than `about`. Every
    /// `about:blank` and `about:srcdoc` frame has the same address, whatever page holds it.
    static func approvable(_ page: String?) -> String? {
        guard let page, let scheme = URL(string: page)?.scheme, scheme.lowercased() != "about" else { return nil }
        return page
    }

    static func outcome(of label: String) -> String? {
        var kept = String.UnicodeScalarView()
        // Decomposed first, so an accent written as one letter is dropped too.
        kept.append(contentsOf: label.decomposedStringWithCanonicalMapping.unicodeScalars.filter {
            $0.properties.generalCategory != .format && $0.properties.generalCategory != .nonspacingMark
        })
        let labelWords = String(kept).lowercased().filter { $0 != "'" && $0 != "\u{2019}" }.split { !$0.isLetter && !$0.isNumber }
        // The first listed word in the label names the outcome, so "Delete post" can delete and
        // "Upload replacement" can send. A word as written wins over one read after a prefix, so
        // "Unsubscribe" is the entry "unsubscribe", not "subscribe" after "un".
        func firstOutcome(in groups: [(outcome: String, entries: [Entry])]) -> String? {
            for start in labelWords.indices {
                for afterPrefix in [false, true] {
                    if let group = groups.first(where: { group in
                        group.entries.contains { $0.matches(labelWords, at: start, afterPrefix: afterPrefix) }
                    }) { return group.outcome }
                }
            }
            return nil
        }
        return firstOutcome(in: outcomes) ?? firstOutcome(in: confirmations)
    }
}
