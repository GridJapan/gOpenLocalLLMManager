// ローカルLLM管理ウィンドウ L2 の専用ウィンドウ。管理サーバーの画面（http://127.0.0.1:…/）を 1 枚の窓に出すだけ。
// manager/build-window.zsh がアプリの形にする（LocalLLMManager.command が自動で行う）
import Cocoa
import WebKit

final class AppDelegate: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate {
    private var window: NSWindow!
    private var web: WKWebView!
    private let url: URL
    private let title: String

    init(url: URL, title: String) { self.url = url; self.title = title }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = WKWebViewConfiguration()
        config.userContentController.add(self, name: "l2")
        web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 720),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = title
        window.minSize = NSSize(width: 360, height: 480)
        window.contentView = web
        window.center()
        window.setFrameAutosaveName("L2ManagerWindow")   // 位置はアプリ（bundle id）ごとに覚える
        window.makeKeyAndOrderFront(nil)
        if let path = Bundle.main.path(forResource: "icon", ofType: "png"), let image = NSImage(contentsOfFile: path) {
            NSApp.applicationIconImage = image   // Dock のアイコン（アプリのアイコンの控えが古いときも、これで出る）
        }
        NSApp.activate(ignoringOtherApps: true)
        web.load(URLRequest(url: url))
    }

    // 画面（app.js）からの頼み: 常に前面・コピー・終了
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let action = body["action"] as? String else { return }
        switch action {
        case "top":
            window.level = (body["value"] as? Bool ?? false) ? .floating : .normal
        case "copy":
            if let text = body["text"] as? String {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
        case "quit":
            NSApp.terminate(nil)
        default:
            break
        }
    }

    // 画面を描く部分が落ちた・読み込みに失敗したときは、真っ黒のままにせず読み直す
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.load(URLRequest(url: url))
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { webView.load(URLRequest(url: self.url)) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

guard CommandLine.arguments.count > 1, let url = URL(string: CommandLine.arguments[1]),
      url.host == "127.0.0.1" else {
    FileHandle.standardError.write("使い方: l2-window http://127.0.0.1:<ポート>/ [窓の題]\n".data(using: .utf8)!)
    exit(2)
}

let app = NSApplication.shared
let delegate = AppDelegate(url: url, title: CommandLine.arguments.count > 2 ? CommandLine.arguments[2] : "ローカルLLM管理ウィンドウ")
app.delegate = delegate
app.setActivationPolicy(.regular)

// メニュー（終了と、入力欄でのコピー・貼り付け）
let mainMenu = NSMenu()
let appItem = NSMenuItem()
let appMenu = NSMenu()
appMenu.addItem(NSMenuItem(title: "Quit LocalLLMManager", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
appItem.submenu = appMenu
mainMenu.addItem(appItem)
let editItem = NSMenuItem()
let editMenu = NSMenu(title: "編集")
editMenu.addItem(NSMenuItem(title: "カット", action: #selector(NSText.cut(_:)), keyEquivalent: "x"))
editMenu.addItem(NSMenuItem(title: "コピー", action: #selector(NSText.copy(_:)), keyEquivalent: "c"))
editMenu.addItem(NSMenuItem(title: "ペースト", action: #selector(NSText.paste(_:)), keyEquivalent: "v"))
editMenu.addItem(NSMenuItem(title: "すべてを選択", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a"))
editItem.submenu = editMenu
mainMenu.addItem(editItem)
app.mainMenu = mainMenu

app.run()
