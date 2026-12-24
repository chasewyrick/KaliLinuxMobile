import Foundation

enum KaliAPIError: LocalizedError, Equatable {
    case unauthorized(String)
    case server(String)
    case http(Int, String)
    case transport(String)
    case decoding(String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .unauthorized(let message):
            return message
        case .server(let message):
            return message
        case .http(let code, let message):
            return message.isEmpty ? "The bridge returned HTTP \(code)." : "\(message) (HTTP \(code))"
        case .transport(let message):
            return message
        case .decoding(let message):
            return message
        case .invalidResponse:
            return "The bridge returned an unexpected response."
        }
    }

    var isUnauthorized: Bool {
        if case .unauthorized = self { return true }
        return false
    }
}

/// HTTP client for the Kali Mobile Bridge.
struct KaliAPIClient {
    let baseURL: URL
    let token: String
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder

    init(baseURL: URL, token: String, session: URLSession? = nil) {
        self.baseURL = baseURL
        self.token = token.trimmingCharacters(in: .whitespacesAndNewlines)

        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 15
            configuration.timeoutIntervalForResource = 30
            configuration.waitsForConnectivity = false
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.httpShouldSetCookies = false
            configuration.httpCookieAcceptPolicy = .never
            self.session = URLSession(configuration: configuration)
        }

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        self.decoder = decoder

        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        self.encoder = encoder
    }

    // MARK: Endpoints

    func health(timeout: TimeInterval = 20) async throws -> HealthResponse {
        try await send(makeRequest(path: "api/v1/health", method: "GET", body: nil, timeout: timeout))
    }

    func status() async throws -> ServerStatus {
        try await send(makeRequest(path: "api/v1/status", method: "GET", body: nil))
    }

    func checkTools(binaries: [String]) async throws -> [String: ToolAvailability] {
        let body = try encoder.encode(ToolsCheckRequest(binaries: binaries))
        let response: ToolsCheckResponse = try await send(
            makeRequest(path: "api/v1/tools/check", method: "POST", body: body)
        )
        return response.tools
    }

    func createTerminalTicket() async throws -> TerminalTicket {
        try await send(makeRequest(path: "api/v1/terminal/ticket", method: "POST", body: nil))
    }

    func run(command: String, timeoutSeconds: Int = 30) async throws -> CommandResult {
        let body = try encoder.encode(
            RunCommandRequest(command: command, timeoutSeconds: timeoutSeconds)
        )
        return try await send(makeRequest(path: "api/v1/run", method: "POST", body: body))
    }

    /// WebSocket URL for the interactive terminal, including the one-time ticket.
    func websocketURL(ticket: String) -> URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.scheme = components.scheme?.lowercased() == "https" ? "wss" : "ws"
        let basePath = (components.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        components.path = "/" + (basePath.isEmpty ? "" : basePath + "/") + "ws/terminal"
        components.queryItems = [URLQueryItem(name: "ticket", value: ticket)]
        return components.url
    }

    // MARK: Request plumbing

    private func endpoint(_ path: String) -> URL {
        baseURL.appendingPathComponent(path)
    }

    private func makeRequest(
        path: String,
        method: String,
        body: Data?,
        timeout: TimeInterval = 20
    ) -> URLRequest {
        var request = URLRequest(url: endpoint(path))
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private func send<Response: Decodable>(_ request: URLRequest) async throws -> Response {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError {
            if error.code == .cancelled {
                throw CancellationError()
            }
            throw KaliAPIError.transport(Self.transportMessage(for: error))
        } catch {
            throw KaliAPIError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw KaliAPIError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let message = Self.errorMessage(from: data)
            if http.statusCode == 401 {
                throw KaliAPIError.unauthorized(
                    message.isEmpty
                        ? "The access token was rejected. Check the token and try again."
                        : message
                )
            }
            throw KaliAPIError.http(
                http.statusCode,
                message.isEmpty ? HTTPURLResponse.localizedString(forStatusCode: http.statusCode) : message
            )
        }

        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw KaliAPIError.decoding("Could not read the bridge response: \(error.localizedDescription)")
        }
    }

    private struct ErrorPayload: Decodable {
        let error: String?
        let message: String?
    }

    private static func errorMessage(from data: Data) -> String {
        if let payload = try? JSONDecoder().decode(ErrorPayload.self, from: data) {
            if let message = payload.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                return message
            }
            if let code = payload.error?.trimmingCharacters(in: .whitespacesAndNewlines), !code.isEmpty {
                return code.replacingOccurrences(of: "_", with: " ").capitalized + "."
            }
        }
        let raw = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.count > 180 ? String(raw.prefix(180)) + "…" : raw
    }

    private static func transportMessage(for error: URLError) -> String {
        switch error.code {
        case .timedOut:
            return "The connection timed out. Check that the bridge is running, reachable, and not blocked by a firewall."
        case .cannotConnectToHost:
            return "Could not connect to the bridge. Is it running and reachable on this network?"
        case .cannotFindHost, .dnsLookupFailed:
            return "That server address could not be resolved. Check the host name or IP."
        case .notConnectedToInternet:
            return "This device is not connected to a network."
        case .networkConnectionLost:
            return "The network connection was lost. Reconnect and try again."
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
             .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot:
            return "The TLS connection failed. Check the bridge's certificate, or use the local http:// address over a trusted network."
        case .appTransportSecurityRequiresSecureConnection:
            return "iOS blocked this connection because of App Transport Security."
        default:
            return "Network error: \(error.localizedDescription)"
        }
    }
}
