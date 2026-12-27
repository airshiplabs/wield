import Foundation
import Testing
@testable import WieldCore

@Suite struct RuleRouterTests {
    private static let safari = RuleRouter.App(name: "Safari", bundleID: "com.apple.Safari", isRunning: true)
    private static let notes = RuleRouter.App(name: "Notes", bundleID: "com.apple.Notes", isRunning: false)
    private static let music = RuleRouter.App(name: "Music", bundleID: "com.apple.Music", isRunning: true)
    private static let printItem = MenuCommand(title: "Print…", shortcut: "⌘P")
    private static let quit = MenuCommand(title: "Quit Safari", shortcut: "⌘Q")
    private static let nouns = ["tab", "section", "button", "dialog", "sidebar", "field", "setting", "settings", "menu", "link", "pane", "window"]
    private static let titles = ["Desktop and Dock", "Privacy & Security", "Sound and Video", "Downloads"]
    private static let router: RuleRouter = {
        // Include real collisions. A guard that only rejects unknown app names cannot pass.
        let names = nouns.map { "my \($0)" } + titles + [
            "Desktop", "Dock", "Tab-Manager", "Notes (Settings)", "Browser.Windows",
            "Editor", "EDITOR", "Mail", "Privacy and Security", "Research and Development", "field_notes",
        ]
        let apps = names.enumerated().map { RuleRouter.App(name: $1, bundleID: "test.\($0)", isRunning: true) }
        let menus = (1...120).map { MenuCommand(title: "Style \($0)") } + [
            printItem, quit, MenuCommand(title: "Print Preview"), MenuCommand(title: "Save"),
            MenuCommand(title: "Save As"), MenuCommand(title: "Zoom", shortcut: "⌘Z"),
            MenuCommand(title: "Zoom", shortcut: "⌘Y"), MenuCommand(title: "Redo", shortcut: "⌘Y"),
            MenuCommand(title: "Stop"), MenuCommand(title: "Undo"), MenuCommand(title: "Reset Layout"),
        ]
        return RuleRouter(apps: apps + [safari, notes, music], uiTitles: titles, menus: menus)
    }()

    private static let commands: [(String, RuleRouter.Intent)] = [
        ("stop", .control(.stop)), (" STOP! ", .control(.stop)), ("cancel.", .control(.cancel)), ("abort", .control(.cancel)),
        ("Stop…", .control(.stop)), ("Stop,", .control(.stop)), ("cancel …", .control(.cancel)),
        ("pause", .control(.pause)), ("resume", .control(.resume)), ("undo", .control(.undo)),
        ("left half", .layout(.leftHalf)), ("right half", .layout(.rightHalf)),
        ("top half", .layout(.topHalf)), ("bottom half", .layout(.bottomHalf)),
        ("fill window", .layout(.fill)), ("center window", .layout(.center)),
        ("maximize window", .layout(.maximize)), ("restore window", .layout(.restore)),
        ("move window to left half", .layout(.leftHalf)), ("move window to right half", .layout(.rightHalf)),
        ("move window to top half", .layout(.topHalf)), ("move window to bottom half", .layout(.bottomHalf)),
        ("open Notes", .openApp(notes)), ("Launch NOTES", .openApp(notes)),
        ("switch to Safari", .focusApp(safari)), ("focus music", .focusApp(music)),
        ("Open   Safari", .focusApp(safari)), ("launch Music", .focusApp(music)),
        ("menu Print…", .menu(printItem)), ("menu Print Pre", .menu(MenuCommand(title: "Print Preview"))),
        ("menu ⌘P", .menu(printItem)), ("menu quit", .menu(quit)), ("menu ⌘Q", .menu(quit)),
        ("menu save", .menu(MenuCommand(title: "Save"))), ("menu style 120", .menu(MenuCommand(title: "Style 120"))),
        ("menu reset lay", .menu(MenuCommand(title: "Reset Layout"))),
    ]

    private static let ambiguous = nouns.map { "open my \($0)" } + [
        "open Desktop and Dock", "switch to Privacy & Security", "launch Privacy and Security", "focus Downloads", "launch Sound and Video",
        "open Notes and Safari", "open Tab-Manager", "open Notes (Settings)", "switch to Browser.Windows",
        "focus field_notes", "close the dialog", "close tab", "close Safari", "quit Safari", "close window",
        "open Safari tab", "switch to the section", "open Settings and click Desktop", "open editor",
        "open Mail", "focus Notes", "switch to Notes", "open Saf", "open", "open Not Installed",
        "Safari", "please launch Safari", "stopwatch", "undo typing", "resume download",
        "move window to left half and quit", "maximize volume", "menu print", "menu zoom",
        "menu ⌘Y", "menu q", "menu qu", "menu", "menu missing", "menu style 12x", "", "approve", "confirm", "do it",
    ]

    @Test(arguments: commands)
    func recognizes(_ phrase: String, _ intent: RuleRouter.Intent) {
        #expect(Self.router.route(phrase) == intent)
    }

    @Test(arguments: ambiguous)
    func declines(_ phrase: String) {
        #expect(Self.router.route(phrase) == nil)
    }

    @Test func preservesWholeAppNamesAndRefusesMissingIdentity() {
        let app = RuleRouter.App(name: "Research and Development", bundleID: "com.example.rd", isRunning: true)
        let unnamed = RuleRouter.App(name: "Unknown", bundleID: "", isRunning: false)
        let router = RuleRouter(apps: [app, unnamed])
        #expect(router.route("focus Research and Development") == .focusApp(app))
        #expect(router.route("open Unknown") == nil)
    }

    @Test func rejectsSensitiveBundleEvenWithAnUnfamiliarName() {
        let app = RuleRouter.App(name: "Inbox", bundleID: "com.apple.mail", isRunning: true)
        #expect(RuleRouter(apps: [app]).route("open inbox") == nil)
    }

    @Test(arguments: [" com.apple.mail", "com.apple.mail\n", "\tcom.apple.mail", " com.example.inbox",
                      "com.example.inbox ", "com.example.in box", "\u{200B}com.apple.mail"])
    func rejectsMalformedAppIdentity(_ id: String) {
        for running in [true, false] {
            let app = RuleRouter.App(name: "Inbox", bundleID: id, isRunning: running)
            #expect(RuleRouter(apps: [app]).route("open Inbox") == nil)
        }
    }

    @Test func shortMenuQueriesRequireExactMatches() {
        let item = MenuCommand(title: "Q", shortcut: "⌘K")
        let router = RuleRouter(menus: [item, Self.quit])
        #expect(router.route("menu q") == .menu(item))
        #expect(router.route("menu ⌘K") == .menu(item))
        #expect(router.route("menu qui") == .menu(Self.quit))
    }

    @Test func menuRiskFollowsTheWholeTitleEvenThroughAShortcut() {
        for title in StepRisk.words + ["Quit", "Delete Item", "Empty Trash…", "Sign Out", "Reset", "Erase",
                                      "Force Quit", "Deauthorize", "Repost", "Unsend", "Réinitialiser", "🗑", "De\u{200B}lete"] {
            let item = MenuCommand(title: title, shortcut: "⌘X")
            let router = RuleRouter(menus: [item])
            #expect(router.route("menu ⌘X") == .menu(item))
            #expect(item.requiresHardwareApproval, "\(title)")
        }
        #expect(!Self.printItem.requiresHardwareApproval)
        #expect(Self.quit.requiresHardwareApproval)
    }

    @Test func routingLatency() {
        let corpus = Self.commands.map(\.0) + Self.ambiguous
        #expect(Self.commands.count >= 30 && Self.ambiguous.count >= 30)
        let clock = ContinuousClock()
        var samples: [Duration] = []
        var matches = 0
        for _ in 0..<20 {
            for phrase in corpus {
                let start = clock.now
                let result = Self.router.route(phrase)
                samples.append(start.duration(to: clock.now))
                if result != nil { matches += 1 }
            }
        }
        #expect(matches == Self.commands.count * 20)
        let p99 = samples.sorted()[samples.count - samples.count / 100 - 1]
        print("Router p99 \(p99), \(samples.count) routes, \(Self.commands.count) commands, \(Self.ambiguous.count) fallthroughs")
        #expect(p99 < .milliseconds(1))
    }
}
