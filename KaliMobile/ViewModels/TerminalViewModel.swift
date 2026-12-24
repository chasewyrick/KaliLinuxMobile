import Foundation
import Combine
import WebKit
import UIKit

enum TerminalConnectionState: Equatable {
    case idle
    case connecting
    case ready
    case closed(String?)
    case failed(String)

    var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    var isConnecting: Bool {
        if case .connecting = self { return true }
        return false
    }

    var isActive: Bool {
        isReady || isConnecting
    }

    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }

    var label: String {
        switch self {
        case .idle: return "Terminal idle"
        case .connecting: return "Connecting…"
        case .ready: return "Shell active"
        case .closed: return "Session ended"
        case .failed: return "Terminal error"
        }
    }

    var detailMessage: String? {
        switch self {
        case .closed(let message):
            return message ?? "The shell session ended."
        case .failed(let message):
            return message
        default:
            return nil
        }
    }
}

/// Owns one xterm.js web view and its WebSocket-backed PTY session.
@MainActor
final class TerminalViewModel: NSObject, ObservableObject {
    @Published var state: TerminalConnectionState = .idle
    @Published var shellDescription: String?

    private(set) weak var webView: WKWebView?
    private var isWebViewLoaded = false
    private var pendingClient: KaliAPIClient?
    private var pendingStart: (client: KaliAPIClient, generation: Int)?
    private var activeIdentity: String?
    private var connectGeneration = 0
    private var pendingRequest: TerminalRequest?
    private var deliveredRequestID: UUID?

    // MARK: Connection lifecycle

    /// Attaches a bridge client and opens a fresh terminal if one is not
    /// already connecting or open for that same endpoint.
    func attach(client: KaliAPIClient) {
        let identity = "\(client.baseURL.absoluteString)|\(client.token)"
        if identity == activeIdentity, state.isActive {
            pendingClient = client
            return
        }

        activeIdentity = identity
        pendingClient = client
        connectGeneration += 1
        let generation = connectGeneration
        state = .connecting
        shellDescription = nil

        guard isWebViewLoaded, webView != nil else {
            pendingStart = (client, generation)
            return
        }
        pendingStart = nil
        Task { await openConnection(client: client, generation: generation) }
    }

    /// Forces a new ticket and WebSocket connection.
    func reconnect(client: KaliAPIClient) {
        activeIdentity = nil
        attach(client: client)
    }

    /// Tears down the terminal when the app disconnects from the bridge.
    func reset() {
        connectGeneration += 1
        pendingClient = nil
        pendingStart = nil
        activeIdentity = nil
        pendingRequest = nil
        state = .idle
        shellDescription = nil
        callJavaScript("window.kaliDisconnect();")
    }

    func register(webView: WKWebView) {
        self.webView = webView
    }

    func handleMissingTerminalResource() {
        state = .failed("The bundled terminal page is missing from the app. Rebuild the app from this project.")
    }

    func webViewDidLoad() {
        isWebViewLoaded = true
        if let start = pendingStart {
            pendingStart = nil
            Task { await openConnection(client: start.client, generation: start.generation) }
        }
    }

    func webViewDidDetach() {
        webView = nil
        isWebViewLoaded = false
        pendingStart = nil
        if state.isActive {
            state = .idle
        }
    }

    private func openConnection(client: KaliAPIClient, generation: Int) async {
        do {
            let ticket = try await client.createTerminalTicket()
            guard generation == connectGeneration, let webView else { return }
            guard let url = client.websocketURL(ticket: ticket.ticket) else {
                state = .failed("Could not build the terminal WebSocket address.")
                return
            }
            let payload: [String: Any] = ["url": url.absoluteString]
            let data = try JSONSerialization.data(withJSONObject: payload)
            let json = String(data: data, encoding: .utf8) ?? "{}"
            do {
                _ = try await webView.evaluateJavaScript("window.kaliConnect(\(json));")
            } catch {
                guard generation == connectGeneration else { return }
                state = .failed("The embedded terminal could not start: \(error.localizedDescription)")
            }
        } catch is CancellationError {
            return
        } catch let error as KaliAPIError {
            guard generation == connectGeneration else { return }
            state = .failed(error.errorDescription ?? "Could not open a terminal session.")
        } catch {
            guard generation == connectGeneration else { return }
            state = .failed(error.localizedDescription)
        }
    }

    // MARK: Commands and keys

    func deliver(_ request: TerminalRequest) {
        guard deliveredRequestID != request.id else { return }
        if state.isReady {
            deliveredRequestID = request.id
            pendingRequest = nil
            sendCommand(request.command)
        } else {
            pendingRequest = request
        }
    }

    func sendKey(_ text: String) {
        guard !text.isEmpty else { return }
        callJavaScript("window.kaliInput(\(jsString(text)));")
    }

    func focus() {
        callJavaScript("window.kaliFocus();")
    }

    func clearLocalScreen() {
        callJavaScript("window.kaliClear();")
    }

    func pasteFromClipboard() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else { return }
        sendKey(text)
        focus()
    }

    private func sendCommand(_ command: String) {
        // In a terminal, Enter is a carriage return. The PTY line discipline
        // converts it to a newline for the shell. Don't grab keyboard focus
        // here: tool output should stay visible until the user taps the
        // terminal (or the keyboard button) to type.
        sendKey(command + "\r")
    }

    private func flushPendingRequest() {
        guard let request = pendingRequest else { return }
        pendingRequest = nil
        guard deliveredRequestID != request.id else { return }
        deliveredRequestID = request.id
        sendCommand(request.command)
    }

    // MARK: JavaScript bridge

    private func handleJavaScriptEvent(type: String, status: String?, message: String?) {
        guard type == "status" else { return }
        switch status {
        case "connecting":
            if !state.isReady {
                state = .connecting
            }
        case "ready":
            state = .ready
            if let message, !message.isEmpty {
                shellDescription = message
            }
            flushPendingRequest()
        case "closed":
            state = .closed(message)
            pendingRequest = nil
        case "error":
            state = .failed(message?.isEmpty == false ? message! : "The terminal connection failed.")
            pendingRequest = nil
        default:
            break
        }
    }

    private func callJavaScript(_ script: String) {
        guard let webView else { return }
        webView.evaluateJavaScript(script, completionHandler: nil)
    }

    private func jsString(_ value: String) -> String {
        guard let data = try? JSONEncoder().encode(value),
              let encoded = String(data: data, encoding: .utf8) else {
            return "\"\""
        }
        return encoded
    }
}

// MARK: - WKScriptMessageHandler

extension TerminalViewModel: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "kaliTerminal", let body = message.body as? [String: Any] else { return }
        let type = body["type"] as? String ?? ""
        let status = body["status"] as? String
        let text = body["message"] as? String
        handleJavaScriptEvent(type: type, status: status, message: text)
    }
}

// MARK: - WKNavigationDelegate

extension TerminalViewModel: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webViewDidLoad()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        handleNavigationError(error)
    }

    private func handleNavigationError(_ error: Error) {
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
            return
        }
        state = .failed("The embedded terminal could not be loaded: \(error.localizedDescription)")
    }
}
