import AppKit
import WebKit

// Usage: page <style: plain|css>
let style = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "plain"
let css = style == "css" ? "::-webkit-scrollbar{width:15px;height:15px;background:#ddd}::-webkit-scrollbar-thumb{background:#888}" : ""
let inner = "<html><head><style>\(css)</style></head><body style='margin:0'><div style='height:1500px;background:linear-gradient(#fff,#0af)'>inner</div></body></html>"
let html = """
<!doctype html><html><head><style>\(css)</style></head><body style="margin:0">
<div style="height:2000px;background:linear-gradient(#fff,#fa0)">main page
<iframe srcdoc="\(inner.replacingOccurrences(of: "\"", with: "&quot;"))" style="position:absolute;left:250px;top:40px;width:250px;height:200px;border:1px solid #000"></iframe>
</div></body></html>
"""

final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    func applicationDidFinishLaunching(_ notification: Notification) {
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 600, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        let web = WKWebView(frame: CGRect(x: 0, y: 0, width: 600, height: 300))
        web.loadHTMLString(html, baseURL: URL(string: "https://scroll.wield.test/main"))
        window.contentView = web
        let screen = NSScreen.screens[0].frame
        window.setFrameTopLeftPoint(CGPoint(x: 100, y: screen.maxY - 100))
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) { NSApp.terminate(nil) }
    }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = Delegate()
app.delegate = delegate
app.run()
