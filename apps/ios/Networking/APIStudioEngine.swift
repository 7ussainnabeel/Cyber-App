import Foundation
import Network
import AegisCore

public enum HTTPMethodType: String, CaseIterable, Codable, Sendable {
    case GET, POST, PUT, PATCH, DELETE, HEAD, OPTIONS
}

public enum APIAuthType: String, CaseIterable, Codable, Sendable {
    case none = "None"
    case bearer = "Bearer Token"
    case basic = "Basic Auth"
    case apiKey = "API Key Header"
}

public struct APIAssertion: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var target: String // "status", "latency_ms", "body_contains", "header_exists"
    public var expected: String

    public init(id: UUID = UUID(), target: String, expected: String) {
        self.id = id
        self.target = target
        self.expected = expected
    }
}

public struct APIAssertionResult: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let description: String
    public let passed: Bool
    public let actual: String
}

public struct APIRequestSpec: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var method: HTTPMethodType
    public var urlString: String
    public var headers: [String: String]
    public var body: String
    public var authType: APIAuthType
    public var authValue: String
    public var assertions: [APIAssertion]

    public init(
        id: UUID = UUID(),
        name: String = "New Request",
        method: HTTPMethodType = .GET,
        urlString: String = "https://httpbin.org/get",
        headers: [String: String] = ["Accept": "application/json"],
        body: String = "",
        authType: APIAuthType = .none,
        authValue: String = "",
        assertions: [APIAssertion] = [APIAssertion(target: "status", expected: "200")]
    ) {
        self.id = id
        self.name = name
        self.method = method
        self.urlString = urlString
        self.headers = headers
        self.body = body
        self.authType = authType
        self.authValue = authValue
        self.assertions = assertions
    }
}

public struct APIResponseSnapshot: Equatable, Sendable {
    public let statusCode: Int
    public let headers: [String: String]
    public let bodyString: String
    public let prettyBody: String
    public let durationMs: Double
    public let byteCount: Int
    public let assertionResults: [APIAssertionResult]
    public let errorMessage: String?
}

public final class APIStudioEngine {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func execute(_ spec: APIRequestSpec) async -> APIResponseSnapshot {
        guard let url = URL(string: spec.urlString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return APIResponseSnapshot(
                statusCode: 0, headers: [:], bodyString: "", prettyBody: "",
                durationMs: 0, byteCount: 0, assertionResults: [],
                errorMessage: "Invalid HTTP/HTTPS URL."
            )
        }

        var req = URLRequest(url: url)
        req.httpMethod = spec.method.rawValue
        req.timeoutInterval = 20

        for (k, v) in spec.headers where !k.isEmpty {
            req.setValue(v, forHTTPHeaderField: k)
        }

        switch spec.authType {
        case .none:
            break
        case .bearer:
            req.setValue("Bearer \(spec.authValue)", forHTTPHeaderField: "Authorization")
        case .basic:
            let encoded = Data(spec.authValue.utf8).base64EncodedString()
            req.setValue("Basic \(encoded)", forHTTPHeaderField: "Authorization")
        case .apiKey:
            req.setValue(spec.authValue, forHTTPHeaderField: "X-API-Key")
        }

        if !spec.body.isEmpty && spec.method != .GET && spec.method != .HEAD {
            req.httpBody = spec.body.data(using: .utf8)
            if req.value(forHTTPHeaderField: "Content-Type") == nil {
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        let start = CFAbsoluteTimeGetCurrent()
        do {
            let (data, response) = try await session.data(for: req)
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
            let http = response as? HTTPURLResponse
            let status = http?.statusCode ?? 0
            var respHeaders: [String: String] = [:]
            if let all = http?.allHeaderFields {
                for (k, v) in all {
                    respHeaders["\(k)"] = "\(v)"
                }
            }
            let rawBody = String(data: data, encoding: .utf8) ?? "<binary \(data.count) bytes>"
            let pretty = Self.prettyJSON(data) ?? rawBody
            let assertions = Self.evaluateAssertions(
                spec.assertions,
                status: status,
                durationMs: elapsedMs,
                headers: respHeaders,
                body: rawBody
            )
            return APIResponseSnapshot(
                statusCode: status,
                headers: respHeaders,
                bodyString: rawBody,
                prettyBody: pretty,
                durationMs: elapsedMs,
                byteCount: data.count,
                assertionResults: assertions,
                errorMessage: nil
            )
        } catch {
            let elapsedMs = (CFAbsoluteTimeGetCurrent() - start) * 1000.0
            return APIResponseSnapshot(
                statusCode: 0, headers: [:], bodyString: "", prettyBody: "",
                durationMs: elapsedMs, byteCount: 0, assertionResults: [],
                errorMessage: error.localizedDescription
            )
        }
    }

    public static func prettyJSON(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data),
              let formatted = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
              let str = String(data: formatted, encoding: .utf8) else {
            return nil
        }
        return str
    }

    /// Sandboxed declarative assertion evaluator (never executes arbitrary scripts/shell)
    public static func evaluateAssertions(
        _ assertions: [APIAssertion],
        status: Int,
        durationMs: Double,
        headers: [String: String],
        body: String
    ) -> [APIAssertionResult] {
        assertions.map { a in
            switch a.target {
            case "status":
                let passed = "\(status)" == a.expected.trimmingCharacters(in: .whitespaces)
                return APIAssertionResult(id: a.id, description: "Status == \(a.expected)", passed: passed, actual: "\(status)")
            case "latency_ms":
                let limit = Double(a.expected) ?? 1000
                let passed = durationMs <= limit
                return APIAssertionResult(id: a.id, description: "Latency <= \(Int(limit))ms", passed: passed, actual: String(format: "%.1fms", durationMs))
            case "body_contains":
                let passed = body.localizedCaseInsensitiveContains(a.expected)
                return APIAssertionResult(id: a.id, description: "Body contains '\(a.expected)'", passed: passed, actual: passed ? "Found" : "Not found")
            case "header_exists":
                let passed = headers.keys.contains { $0.caseInsensitiveCompare(a.expected) == .orderedSame }
                return APIAssertionResult(id: a.id, description: "Header '\(a.expected)' exists", passed: passed, actual: passed ? "Present" : "Missing")
            default:
                return APIAssertionResult(id: a.id, description: "Unknown rule '\(a.target)'", passed: false, actual: "Unsupported")
            }
        }
    }

    public static func parseCurlCommand(_ curl: String) -> APIRequestSpec? {
        let tokens = shellTokenize(curl)
        guard tokens.first?.lowercased() == "curl" else { return nil }
        var method: HTTPMethodType = .GET
        var urlString = ""
        var headers: [String: String] = [:]
        var body = ""

        var i = 1
        while i < tokens.count {
            let t = tokens[i]
            if (t == "-X" || t == "--request") && i + 1 < tokens.count {
                method = HTTPMethodType(rawValue: tokens[i + 1].uppercased()) ?? .GET
                i += 2
            } else if (t == "-H" || t == "--header") && i + 1 < tokens.count {
                let raw = tokens[i + 1]
                let parts = raw.split(separator: ":", maxSplits: 1)
                if parts.count == 2 {
                    headers[String(parts[0]).trimmingCharacters(in: .whitespaces)] = String(parts[1]).trimmingCharacters(in: .whitespaces)
                }
                i += 2
            } else if (t == "-d" || t == "--data" || t == "--data-raw") && i + 1 < tokens.count {
                body = tokens[i + 1]
                if method == .GET { method = .POST }
                i += 2
            } else if t.hasPrefix("http://") || t.hasPrefix("https://") {
                urlString = t
                i += 1
            } else {
                i += 1
            }
        }
        guard !urlString.isEmpty else { return nil }
        return APIRequestSpec(name: "Imported cURL", method: method, urlString: urlString, headers: headers, body: body)
    }

    private static func shellTokenize(_ input: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quote: Character? = nil
        for ch in input {
            if let q = quote {
                if ch == q {
                    quote = nil
                } else {
                    current.append(ch)
                }
            } else if ch == "'" || ch == "\"" {
                quote = ch
            } else if ch.isWhitespace {
                if !current.isEmpty {
                    tokens.append(current)
                    current = ""
                }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    public static func tcpPortProbe(host: String, port: UInt16, timeoutSeconds: Double = 2.0) async -> Bool {
        guard let nwPort = NWEndpoint.Port(rawValue: port) else { return false }
        let connection = NWConnection(host: NWEndpoint.Host(host), port: nwPort, using: .tcp)
        return await withCheckedContinuation { cont in
            let stateBox = ProbeOnce()
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if stateBox.claim() {
                        connection.cancel()
                        cont.resume(returning: true)
                    }
                case .failed, .cancelled:
                    if stateBox.claim() {
                        cont.resume(returning: false)
                    }
                default:
                    break
                }
            }
            connection.start(queue: .global())
            DispatchQueue.global().asyncAfter(deadline: .now() + timeoutSeconds) {
                if stateBox.claim() {
                    connection.cancel()
                    cont.resume(returning: false)
                }
            }
        }
    }
}

private final class ProbeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var claimed = false
    func claim() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if claimed { return false }
        claimed = true
        return true
    }
}
