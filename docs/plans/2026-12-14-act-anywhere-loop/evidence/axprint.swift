import AppKit
import ApplicationServices

func attr(_ e: AXUIElement, _ name: String) -> AnyObject? {
    var v: AnyObject?; return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}
func frame(_ e: AXUIElement) -> String {
    var p = CGPoint.zero, s = CGSize.zero
    if let pv = attr(e, kAXPositionAttribute) { AXValueGetValue(pv as! AXValue, .cgPoint, &p) }
    if let sv = attr(e, kAXSizeAttribute) { AXValueGetValue(sv as! AXValue, .cgSize, &s) }
    return "(\(Int(p.x)),\(Int(p.y)) \(Int(s.width))x\(Int(s.height)))"
}
func describe(_ e: AXUIElement) -> String {
    let role = attr(e, kAXRoleAttribute) as? String ?? "?"
    let sub = attr(e, kAXSubroleAttribute) as? String
    let url = attr(e, "AXURL").map { "\($0)" }
    let orient = attr(e, kAXOrientationAttribute) as? String
    return "\(role)\(sub.map { " [\($0)]" } ?? "") \(frame(e))\(url.map { " url=\($0)" } ?? "")\(orient.map { " \($0)" } ?? "")"
}
func tree(_ e: AXUIElement, _ depth: Int, _ max: Int) {
    print(String(repeating: "  ", count: depth) + describe(e))
    guard depth < max, let kids = attr(e, kAXChildrenAttribute) as? [AXUIElement] else { return }
    for k in kids { tree(k, depth + 1, max) }
}
let args = CommandLine.arguments
let sys = AXUIElementCreateSystemWide()
for i in stride(from: 1, to: args.count - 1, by: 2) {
    let x = Float(args[i])!, y = Float(args[i + 1])!
    var hit: AXUIElement?
    let err = AXUIElementCopyElementAtPosition(sys, x, y, &hit)
    print("== hit at \(x),\(y): \(err.rawValue)")
    if hit == nil, let pidText = ProcessInfo.processInfo.environment["APP_PID"], let pid = pid_t(pidText) {
        let appErr = AXUIElementCopyElementAtPosition(AXUIElementCreateApplication(pid), x, y, &hit)
        print("   app-level hit: \(appErr.rawValue)")
    }
    guard var cur = hit else { continue }
    var chain: [AXUIElement] = []
    while true {
        chain.append(cur)
        print("  " + describe(cur))
        guard let pv = attr(cur, kAXParentAttribute) else { break }; let p = pv as! AXUIElement
        let r = attr(p, kAXRoleAttribute) as? String
        cur = p
        if r == "AXApplication" { break }
    }
    for el in chain where (attr(el, kAXRoleAttribute) as? String) == "AXScrollArea" {
        print("  -- children of scroll area \(frame(el)):")
        for k in attr(el, kAXChildrenAttribute) as? [AXUIElement] ?? [] { print("     " + describe(k)) }
    }
}
if args.count == 2, false {
    let pid = pid_t(args[1])!
    tree(AXUIElementCreateApplication(pid), 0, 7)
}
