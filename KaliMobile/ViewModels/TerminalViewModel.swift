import Foundation
import Combine
import WebKit
import UIKit
import os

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

    private let logger = Logger(subsystem: "com.chasewyrick.kalilinuxmobile", category: "terminal")

    private(set) weak var webView: WKWebView?
    private var isWebViewLoaded = false
    private var pendingClient: KaliAPIClient?
    private var pendingStart: (client: KaliAPIClient, generation: Int)?
    private var activeIdentity: String?
    private var connectGeneration = 0
    private var pendingRequest: TerminalRequest?
    private var deliveredRequestID: UUID?
    private var watchdogTask: Task<Void, Never>?
    private var autoRetryAvailable = true

    // MARK: Connection lifecycle

    /// Attaches a bridge client and opens a fresh terminal if one is not
    /// already connecting or open for that same endpoint.
    func attach(client: KaliAPIClient) {
        let identity = "\(client.baseURL.absoluteString)|\(client.token)"
        if identity == activeIdentity, state.isActive {
            pendingClient = client
            return
        }
        if !state.isActive {
            autoRetryAvailable = true
        }

        cancelWatchdog()
        activeIdentity = identity
        pendingClient = client
        connectGeneration += 1
        let generation = connectGeneration
        state = .connecting
        shellDescription = nil

        guard isWebViewLoaded, webView != nil else {
            pendingStart = (client, generation)
            startWatchdog(generation: generation)
            logger.info("attach: waiting for the embedded terminal page to finish loading")
            return
        }
        pendingStart = nil
        startWatchdog(generation: generation)
        logger.info("attach: starting ticket request on loaded terminal page")
        Task { await openConnection(client: client, generation: generation) }
    }

    /// Forces a new ticket and WebSocket connection.
    func reconnect(client: KaliAPIClient) {
        logger.info("reconnect requested by user")
        cancelWatchdog()
        autoRetryAvailable = true
        activeIdentity = nil
        attach(client: client)
        reloadTerminalPageIfNeeded()
    }

    /// Tears down the terminal when the app disconnects from the bridge.
    func reset() {
        cancelWatchdog()
        autoRetryAvailable = true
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

    func logTerminalPageLoad() {
        logger.info("loading embedded terminal page")
    }

    func handleMissingTerminalResource() {
        state = .failed("The bundled terminal page is missing from the app. Rebuild the app from this project.")
    }

    func webViewDidLoad() {
        isWebViewLoaded = true
        logger.info("embedded terminal page finished loading; pending start: \(self.pendingStart != nil, privacy: .public)")
        if let start = pendingStart {
            pendingStart = nil
            Task { await openConnection(client: start.client, generation: start.generation) }
        }
    }

    func webViewDidDetach() {
        cancelWatchdog()
        webView = nil
        isWebViewLoaded = false
        pendingStart = nil
        if state.isActive {
            state = .idle
        }
        logger.info("embedded terminal view detached")
    }

    private func openConnection(client: KaliAPIClient, generation: Int) async {
        do {
            logger.info("requesting a one-time terminal ticket")
            let ticket = try await client.createTerminalTicket()
            guard generation == connectGeneration, let webView else {
                logger.info("ignoring stale terminal ticket result")
                return
            }
            guard let url = client.websocketURL(ticket: ticket.ticket) else {
                cancelWatchdog()
                state = .failed("Could not build the terminal WebSocket address.")
                return
            }
            let payload: [String: Any] = ["url": url.absoluteString]
            let data = try JSONSerialization.data(withJSONObject: payload)
            let json = String(data: data, encoding: .utf8) ?? "{}"
            logger.info("ticket received; asking xterm.js to open the WebSocket")
            do {
                _ = try await webView.evaluateJavaScript("window.kaliConnect(\(json));")
                logger.info("kaliConnect evaluated")
            } catch {
                guard generation == connectGeneration else { return }
                cancelWatchdog()
                logger.error("kaliConnect failed: \(error.localizedDescription, privacy: .public)")
                state = .failed("The embedded terminal could not start: \(error.localizedDescription)")
            }
        } catch is CancellationError {
            return
        } catch let error as KaliAPIError {
            guard generation == connectGeneration else { return }
            cancelWatchdog()
            logger.error("terminal ticket failed: \(error.localizedDescription, privacy: .public)")
            state = .failed(error.errorDescription ?? "Could not open a terminal session.")
        } catch {
            guard generation == connectGeneration else { return }
            cancelWatchdog()
            logger.error("terminal setup failed: \(error.localizedDescription, privacy: .public)")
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
        logger.info("xterm status event: \(status ?? "nil", privacy: .public)")
        switch status {
        case "connecting":
            if !state.isReady {
                state = .connecting
            }
        case "ready":
            cancelWatchdog()
            autoRetryAvailable = true
            state = .ready
            if let message, !message.isEmpty {
                shellDescription = message
            }
            flushPendingRequest()
        case "closed":
            cancelWatchdog()
            state = .closed(message)
            pendingRequest = nil
        case "error":
            let text = message?.isEmpty == false ? message! : "The terminal connection failed."
            // A stalled WebSocket handshake (for example after the app wakes
            // up on a different network) gets one fresh ticket and retry.
            if autoRetryAvailable, text.localizedCaseInsensitiveContains("timed out"),
               let client = pendingClient {
                autoRetryAvailable = false
                logger.info("terminal WebSocket timed out; retrying once with a fresh ticket")
                cancelWatchdog()
                activeIdentity = nil
                attach(client: client)
                return
            }
            cancelWatchdog()
            logger.error("xterm reported an error: \(text, privacy: .public)")
            state = .failed(text)
            pendingRequest = nil
        default:
            break
        }
    }

    private func startWatchdog(generation: Int) {
        cancelWatchdog()
        watchdogTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 12_000_000_000)
            guard !Task.isCancelled, let self, generation == self.connectGeneration else { return }
            if self.state.isConnecting {
                if self.autoRetryAvailable, let client = self.pendingClient {
                    self.autoRetryAvailable = false
                    self.activeIdentity = nil
                    if self.isWebViewLoaded {
                        self.logger.info("terminal watchdog fired; retrying once with a fresh ticket")
                        self.attach(client: client)
                    } else {
                        self.logger.info("terminal watchdog fired while the page was still loading; reloading it and retrying once")
                        self.attach(client: client)
                        self.reloadTerminalPageIfNeeded()
                    }
                    return
                }
                self.logger.error("terminal watchdog fired: still connecting after 24 seconds")
                self.state = .failed("The terminal did not become ready in time. Tap Reconnect to try again.")
            }
        }
    }

    /// Reloads the bundled terminal page when a previous load stalled or
    /// failed. A pending start registered by attach() will run on didFinish.
    private func reloadTerminalPageIfNeeded() {
        guard !isWebViewLoaded, let webView, let url = TerminalResourceLocator.terminalHTMLURL() else { return }
        logger.info("loading embedded terminal page")
        webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
    }

    private func cancelWatchdog() {
        watchdogTask?.cancel()
        watchdogTask = nil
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
        cancelWatchdog()
        logger.error("terminal navigation failed: \(error.localizedDescription, privacy: .public)")
        state = .failed("The embedded terminal could not be loaded: \(error.localizedDescription)")
    }
}
