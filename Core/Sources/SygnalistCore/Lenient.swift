import Foundation

/// A list that drops the rows it can't read, so one broken row never hides the rest.
public struct Lossy<Row: Decodable & Equatable & Sendable>: Decodable, Equatable, Sendable {
    public var rows: [Row]
    public init(_ rows: [Row] = []) { self.rows = rows }

    private struct Skip: Decodable { init(from decoder: Decoder) throws {} }

    public init(from decoder: Decoder) throws {
        var list = try decoder.unkeyedContainer()
        var out: [Row] = []
        while !list.isAtEnd {
            if let row = try? list.decode(Row.self) { out.append(row) } else { _ = try list.decode(Skip.self) }
        }
        rows = out
    }
}

/// One value that may be broken without taking its neighbours down.
struct Soft<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws { value = try? T(from: decoder) }
}

extension KeyedDecodingContainer {
    /// The value, or nil when it is missing, null or of another type.
    func soft<T: Decodable>(_ type: T.Type, _ key: Key) -> T? { (try? decodeIfPresent(type, forKey: key)) ?? nil }

    func list<Row>(_ key: Key) -> [Row] where Row: Decodable & Equatable & Sendable { soft(Lossy<Row>.self, key)?.rows ?? [] }

    /// A keyed set where one broken entry doesn't hide the others.
    func map<T: Decodable>(_ type: T.Type, _ key: Key) -> [String: T] { (soft([String: Soft<T>].self, key) ?? [:]).compactMapValues(\.value) }

    /// Milliseconds since 1970. 0 and nonsense are no date.
    func date(_ key: Key) -> Date? {
        guard let ms = soft(Double.self, key), ms > 0, ms.isFinite else { return nil }
        return Date(timeIntervalSince1970: ms / 1000)
    }

    /// Yes and no as the Mac writes them: true, or 1.
    func flag(_ key: Key) -> Bool { soft(Bool.self, key) ?? ((soft(Double.self, key) ?? 0) != 0) }

    /// A web address he can be sent to: https only.
    func link(_ key: Key) -> URL? {
        guard let text = soft(String.self, key), let url = URL(string: text), url.scheme == "https", url.host != nil else { return nil }
        return url
    }
}
