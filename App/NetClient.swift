import Foundation

/// Cliente WebSocket muy simple (mensajes JSON).
final class NetClient: NSObject, URLSessionWebSocketDelegate {
    var onMessage: (([String: Any]) -> Void)?
    var onOpen: (() -> Void)?
    var onClose: ((String) -> Void)?

    private var session: URLSession!
    private var task: URLSessionWebSocketTask?
    private var pingTimer: Timer?
    private(set) var isOpen = false

    override init() {
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: OperationQueue.main)
    }

    static func normalize(_ raw: String) -> URL? {
        var t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return nil }
        if t.hasPrefix("https://") {
            t = "wss://" + String(t.dropFirst(8))
        } else if t.hasPrefix("http://") {
            t = "ws://" + String(t.dropFirst(7))
        } else if !t.hasPrefix("ws://") && !t.hasPrefix("wss://") {
            t = "wss://" + t
        }
        while t.hasSuffix("/") { t.removeLast() }
        return URL(string: t)
    }

    func connect(_ url: URL) {
        close()
        let req = URLRequest(url: url, timeoutInterval: 90)
        let t = session.webSocketTask(with: req)
        task = t
        t.resume()
        listen(t)
        pingTimer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            self?.task?.sendPing { _ in }
        }
    }

    func close() {
        pingTimer?.invalidate()
        pingTimer = nil
        isOpen = false
        let t = task
        task = nil
        t?.cancel(with: .goingAway, reason: nil)
    }

    func send(_ obj: [String: Any]) {
        guard isOpen, let t = task,
              let d = try? JSONSerialization.data(withJSONObject: obj),
              let s = String(data: d, encoding: .utf8) else { return }
        t.send(.string(s)) { _ in }
    }

    private func fail(_ reason: String) {
        guard task != nil else { return }
        close()
        onClose?(reason)
    }

    private func listen(_ t: URLSessionWebSocketTask) {
        t.receive { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self, t === self.task else { return }
                switch result {
                case .failure(let e):
                    self.fail(e.localizedDescription)
                case .success(let msg):
                    var data: Data?
                    switch msg {
                    case .string(let s): data = s.data(using: .utf8)
                    case .data(let d): data = d
                    @unknown default: break
                    }
                    if let data = data,
                       let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                        self.onMessage?(obj)
                    }
                    self.listen(t)
                }
            }
        }
    }

    // MARK: URLSessionWebSocketDelegate
    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol proto: String?) {
        guard webSocketTask === task else { return }
        isOpen = true
        onOpen?()
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask,
                    didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        guard webSocketTask === task else { return }
        fail("conexión cerrada")
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard task === self.task, let error = error else { return }
        fail(error.localizedDescription)
    }
}
