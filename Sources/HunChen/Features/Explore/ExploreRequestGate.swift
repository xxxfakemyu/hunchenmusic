import Foundation

/// 探索页每个分类架子都会拉一次列表；一屏十几个分类同时打过去会被平台限流
/// （“操作频繁，请稍候再试”）。这里把并发压到 2 个，并在两次请求之间留间隔。
final class ExploreRequestGate: @unchecked Sendable {
    static let shared = ExploreRequestGate(limit: 2)

    private let lock = NSLock()
    private let limit: Int
    private var active = 0
    private var waiters: [CheckedContinuation<Void, Never>] = []

    init(limit: Int) { self.limit = limit }

    func acquire() async {
        await withCheckedContinuation { continuation in
            lock.lock()
            if active < limit {
                active += 1
                lock.unlock()
                continuation.resume()
            } else {
                waiters.append(continuation)
                lock.unlock()
            }
        }
    }

    func release() {
        lock.lock()
        if waiters.isEmpty {
            active = max(0, active - 1)
            lock.unlock()
            return
        }
        let next = waiters.removeFirst()
        lock.unlock()
        next.resume()
    }

    /// 冷却一拍，避免两个架子背靠背把同一个接口打成突发。
    static func cooldown() async {
        try? await Task.sleep(nanoseconds: 250_000_000)
    }
}
