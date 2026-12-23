import Foundation

/// Sends one request. The real one is URLSession; the checks use a pretend Mac.
public protocol Wire: Sendable {
    func send(_ request: URLRequest) async throws -> (Data, Int)
}

public final class WebWire: NSObject, Wire, URLSessionTaskDelegate, @unchecked Sendable {
    /// Far more than the Mac ever says. Anything bigger is not the Mac.
    public static let most = 12 * 1024 * 1024
    private let timeout: TimeInterval
    private lazy var session: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = timeout
        c.timeoutIntervalForResource = timeout * 3
        c.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: c, delegate: self, delegateQueue: nil)
    }()
    public init(timeout: TimeInterval = 15) { self.timeout = timeout; super.init(); _ = session }

    /// Through a file, so a huge answer never sits in memory.
    public func send(_ request: URLRequest) async throws -> (Data, Int) {
        if request.httpMethod == "POST" {
            let (data, response) = try await session.data(for: request)
            return (data, (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        let (file, response) = try await session.download(for: request)
        defer { try? FileManager.default.removeItem(at: file) }
        let size = (try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int) ?? 0
        guard size <= WebWire.most else { throw URLError(.dataLengthExceedsMaximum) }
        return (try Data(contentsOf: file), (response as? HTTPURLResponse)?.statusCode ?? 0)
    }

    /// The Mac never sends the app elsewhere.
    public func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest) async -> URLRequest? { nil }
}

public enum TapResult: Equatable, Sendable {
    case done
    case refused          // the Mac said no: sending it again won't help
    case notSent          // it never got there: the same tap can go again
    case noAnswer         // it may have got there
}

/// The Mac, as the app, the widget and Siri talk to it.
public struct Mac: Sendable {
    public let address: URL
    private let wire: Wire

    /// Takes "my-mac.example" or "https://my-mac.example/jobs". Nil unless it is a plain https address: job data never
    /// goes over an open line.
    public init?(address: String, wire: Wire = WebWire()) {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        while text.hasSuffix("/") { text.removeLast() }
        if !text.isEmpty, !text.contains("://") { text = "https://" + text }
        guard var parts = URLComponents(string: text), parts.scheme?.lowercased() == "https", let host = parts.host, host.contains("."),
              parts.user == nil, parts.password == nil, parts.query == nil, parts.fragment == nil else { return nil }
        if parts.path.isEmpty { parts.path = "/jobs" }
        guard let url = parts.url else { return nil }
        self.address = url
        self.wire = wire
    }

    private func url(_ path: String, query: String? = nil) -> URL {
        var parts = URLComponents(url: address, resolvingAgainstBaseURL: false)!
        parts.path += "/" + path
        parts.percentEncodedQuery = query
        return parts.url!
    }

    /// The answer as it came, for the shelf.
    /// - Parameter why: a few words the widget left about its last turn, for the Mac's log. Letters, digits and a little punctuation only.
    public func answer(why: String = "") async throws -> Data {
        let said = String(why.filter { $0.isLetter || $0.isNumber || " :.,-".contains($0) }.prefix(200))
        let query = said.isEmpty ? "app" : "app&why=" + (said.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")
        let (data, code) = try await wire.send(URLRequest(url: url("state", query: query)))
        guard code == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    public func state() async throws -> MacState { try MacState.read(await answer()) }

    /// One interview's prep and his marks on it. Nil sheet until the Mac has made one.
    public func prep(_ co: String) async throws -> PrepAnswer {
        guard co.range(of: #"^[a-z0-9]{1,60}\z"#, options: .regularExpression) != nil else { throw URLError(.unsupportedURL) }
        let (data, code) = try await wire.send(URLRequest(url: url("prep", query: "co=" + co)))
        guard code == 200 else { throw URLError(.badServerResponse) }
        return try PrepAnswer.read(data)
    }

    /// Everything the Mac noticed: waiting and kept.
    public func learned() async throws -> [Learned] {
        let (data, code) = try await wire.send(URLRequest(url: url("learned")))
        guard code == 200 else { throw URLError(.badServerResponse) }
        return try Learned.read(data)
    }

    /// A picture the Mac named: a logo, or a resume's first page. Nothing else is ever fetched.
    public func picture(_ named: String?) async throws -> Data {
        guard let path = Mac.picturePath(named) else { throw URLError(.unsupportedURL) }
        let (data, code) = try await wire.send(URLRequest(url: url(path)))
        guard code == 200 else { throw URLError(.badServerResponse) }
        return data
    }

    /// "/jobs/logo/abc.png?v=1" -> "logo/abc.png", "/jobs/file/x.pdf" -> "file/x.png" (its first page),
    /// and the widget's one picture of the boards. Nil for anything else.
    public static func picturePath(_ named: String?) -> String? {
        guard let named else { return nil }
        let bare = named.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)[0]
        if bare.range(of: #"^/jobs/logo/[a-z0-9]{1,40}\.png\z"#, options: .regularExpression) != nil { return String(bare.dropFirst(6)) }
        if bare == "/jobs/art/trail.png" { return "art/trail.png" }
        if bare.range(of: #"^/jobs/file/[A-Za-z0-9_-]{1,40}\.pdf\z"#, options: .regularExpression) != nil { return String(bare.dropFirst(6).dropLast(3)) + "png" }
        return nil
    }

    public func send(_ tap: Tap) async -> TapResult {
        var r = URLRequest(url: url(tap.path))
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("1", forHTTPHeaderField: "X-Job-Hunt")
        r.setValue(tap.mark, forHTTPHeaderField: "X-Tap")
        guard let body = try? JSONEncoder().encode(tap.body) else { return .refused }
        r.httpBody = body
        do {
            switch try await wire.send(r).1 {
            case 200: return .done
            case 400, 404, 409, 413: return .refused
            case 403: return .notSent        // the Mac isn't sure yet who is asking. It did nothing.
            default: return .noAnswer
            }
        } catch let e as URLError where Mac.neverLeft.contains(e.code) {
            return .notSent
        } catch { return .noAnswer }
    }

    private static let neverLeft: Set<URLError.Code> = [
        .notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed, .callIsActive,
        .internationalRoamingOff, .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
        .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot, .appTransportSecurityRequiresSecureConnection,
    ]
}
