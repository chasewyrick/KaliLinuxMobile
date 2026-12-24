import SwiftUI
import WebKit

/// Hosts the bundled xterm.js page that renders the interactive PTY.
struct XTermView: UIViewRepresentable {
    @ObservedObject var model: TerminalViewModel

    func makeCoordinator() -> TerminalViewModel {
        model
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.userContentController.add(model, name: "kaliTerminal")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = model
        webView.isOpaque = false
        webView.backgroundColor = UIColor(hex: 0x070B11)
        webView.scrollView.backgroundColor = UIColor(hex: 0x070B11)
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false
        webView.allowsLinkPreview = false
        webView.accessibilityIdentifier = "kaliTerminalWebView"
        model.register(webView: webView)

        if let url = TerminalResourceLocator.terminalHTMLURL() {
            model.logTerminalPageLoad()
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            Task { @MainActor in
                model.handleMissingTerminalResource()
            }
        }
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        model.register(webView: webView)
    }

    static func dismantleUIView(_ webView: WKWebView, coordinator: TerminalViewModel) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "kaliTerminal")
        webView.navigationDelegate = nil
        coordinator.webViewDidDetach()
    }
}

/// Finds `terminal.html` whether Xcode placed it at the bundle root or kept
/// it inside a synchronized subfolder.
enum TerminalResourceLocator {
    static func terminalHTMLURL() -> URL? {
        if let direct = Bundle.main.url(forResource: "terminal", withExtension: "html") {
            return direct
        }
        guard let root = Bundle.main.resourceURL,
              let enumerator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
              ) else {
            return nil
        }
        for case let url as URL in enumerator where url.lastPathComponent == "terminal.html" {
            return url
        }
        return nil
    }
}
