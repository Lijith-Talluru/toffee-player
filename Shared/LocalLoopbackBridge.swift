import Foundation
import Network

public enum LoopbackBridgeConfig {
    public static let defaultPort: UInt16 = 47892
}

/// Lightweight in-app TCP/HTTP loopback server (`127.0.0.1`) that serves live
/// `WidgetPlaybackSnapshot` JSON and cached album artwork JPEG bytes to `VinylWidget`
/// when App Groups is unavailable on Free Personal Team builds.
public final class LocalLoopbackBridgeServer: @unchecked Sendable {
    public static let shared = LocalLoopbackBridgeServer()

    private let lock = NSLock()
    private let queue = DispatchQueue(label: "com.personal.vinyl.loopback", qos: .userInitiated)
    private let encoder: JSONEncoder

    private var listener: NWListener?
    private var snapshotJSONData: Data
    private var artworkJPEGData: Data?
    private(set) public var activePort: UInt16

    public init(port: UInt16 = LoopbackBridgeConfig.defaultPort) {
        self.activePort = port
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        self.encoder = encoder
        self.snapshotJSONData = (try? encoder.encode(WidgetPlaybackSnapshot.idle)) ?? Data("{}".utf8)
    }

    public func update(snapshot: WidgetPlaybackSnapshot, artworkData: Data?) {
        let encoded = (try? encoder.encode(snapshot)) ?? Data("{}".utf8)
        lock.lock()
        snapshotJSONData = encoded
        if let artworkData {
            artworkJPEGData = artworkData
        } else if snapshot.artworkFileName == nil {
            artworkJPEGData = nil
        }
        lock.unlock()
    }

    public func start() {
        lock.lock()
        if listener != nil {
            lock.unlock()
            return
        }
        let configuredPort = activePort
        lock.unlock()

        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        if configuredPort > 0, let nwPort = NWEndpoint.Port(rawValue: configuredPort) {
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: nwPort)
        } else {
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: .any)
        }

        guard let newListener = try? NWListener(using: params) else { return }

        newListener.stateUpdateHandler = { [weak self, weak newListener] state in
            guard let self else { return }
            switch state {
            case .ready:
                if let port = newListener?.port?.rawValue {
                    self.lock.lock()
                    self.activePort = port
                    self.lock.unlock()
                }
            case .failed, .cancelled:
                self.lock.lock()
                if self.listener === newListener {
                    self.listener = nil
                }
                self.lock.unlock()
            default:
                break
            }
        }

        newListener.newConnectionHandler = { [weak self] connection in
            self?.handle(connection)
        }

        lock.lock()
        listener = newListener
        lock.unlock()

        newListener.start(queue: queue)
    }

    public func stop() {
        lock.lock()
        let current = listener
        listener = nil
        lock.unlock()
        current?.cancel()
    }

    private func handle(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, _, error in
            guard let self, error == nil else {
                connection.cancel()
                return
            }

            let requestText = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let firstLine = requestText.components(separatedBy: "\r\n").first ?? ""
            let path = firstLine.split(separator: " ").dropFirst().first.map(String.init) ?? "/snapshot"

            let responseData: Data
            if path.hasPrefix("/artwork") {
                self.lock.lock()
                let art = self.artworkJPEGData
                self.lock.unlock()

                if let art, !art.isEmpty {
                    responseData = Self.makeHTTPResponse(
                        statusLine: "200 OK",
                        contentType: "image/jpeg",
                        body: art
                    )
                } else {
                    responseData = Self.makeHTTPResponse(
                        statusLine: "404 Not Found",
                        contentType: "text/plain; charset=utf-8",
                        body: Data()
                    )
                }
            } else {
                self.lock.lock()
                let body = self.snapshotJSONData
                self.lock.unlock()
                responseData = Self.makeHTTPResponse(
                    statusLine: "200 OK",
                    contentType: "application/json; charset=utf-8",
                    body: body
                )
            }

            connection.send(content: responseData, completion: .contentProcessed { _ in
                connection.cancel()
            })
        }
    }

    private static func makeHTTPResponse(statusLine: String, contentType: String, body: Data) -> Data {
        let header = "HTTP/1.1 \(statusLine)\r\nContent-Type: \(contentType)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
        var payload = Data(header.utf8)
        payload.append(body)
        return payload
    }
}

/// Client used by `VinylWidget` extensions to query live playback state from the main
/// app's loopback HTTP server when App Groups is unavailable on Personal Team builds.
public enum LocalLoopbackBridgeClient {
    private static let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 0.75
        config.timeoutIntervalForResource = 1.0
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return URLSession(configuration: config)
    }()

    public static func fetchSnapshot(port: UInt16 = LoopbackBridgeConfig.defaultPort) async -> WidgetPlaybackSnapshot? {
        guard let url = URL(string: "http://127.0.0.1:\(port)/snapshot") else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 0.75)
        request.httpMethod = "GET"

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            return try decoder.decode(WidgetPlaybackSnapshot.self, from: data)
        } catch {
            return nil
        }
    }

    public static func fetchArtwork(port: UInt16 = LoopbackBridgeConfig.defaultPort) async -> Data? {
        guard let url = URL(string: "http://127.0.0.1:\(port)/artwork") else { return nil }
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 0.75)
        request.httpMethod = "GET"

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }
}
