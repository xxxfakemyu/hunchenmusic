import Foundation
import Combine

/// 酷狗概念版的每日签到：先领一天「畅听 VIP」，再把它升级成概念版 VIP。
/// 参照 umr-xiaomai/kgka_Music_hl 的领法，直接走酷狗网关，不经过任何中转服务。
@MainActor
final class KugouConceptCheckIn: ObservableObject {
    static let shared = KugouConceptCheckIn()

    /// Same words the reference project uses.
    enum Outcome: Equatable {
        case claimed
        case upgraded
        case alreadyClaimed
        case failed(String)
        case noAccount
    }

    @Published private(set) var outcome: Outcome?
    @Published private(set) var message: String = "还没签到"
    @Published private(set) var lastRun: Date? {
        didSet { defaults.set(lastRun, forKey: Keys.lastTime) }
    }
    @Published private(set) var isRunning = false

    private enum Keys {
        static let enabled = "settings.kugouConceptCheckIn.enabled"
        static let lastDay = "settings.kugouConceptCheckIn.lastDay"
        static let lastTime = "settings.kugouConceptCheckIn.lastTime"
        static let lastMessage = "settings.kugouConceptCheckIn.lastMessage"
    }

    private let defaults = UserDefaults.standard

    var enabled: Bool {
        get {
            if defaults.object(forKey: Keys.enabled) == nil { return true }
            return defaults.bool(forKey: Keys.enabled)
        }
        set {
            objectWillChange.send()
            defaults.set(newValue, forKey: Keys.enabled)
        }
    }

    private init() {
        lastRun = defaults.object(forKey: Keys.lastTime) as? Date
        message = defaults.string(forKey: Keys.lastMessage) ?? "还没签到"
    }

    /// Called on launch: one check-in per day, only when an account is saved.
    func runIfNeeded() async {
        guard enabled, !isRunning else { return }
        guard await credentials() != nil else { return }
        let day = Self.dayKey(Date())
        guard defaults.string(forKey: Keys.lastDay) != day else { return }
        await checkIn(force: false)
    }

    /// The button in Settings: always runs, even if today already ran.
    func checkInNow() async {
        await checkIn(force: true)
    }

    private func checkIn(force: Bool) async {
        guard !isRunning else { return }
        guard let credentials = await credentials() else {
            finish(.noAccount, "还没登录酷狗概念版，先在「我的」里登录", day: nil)
            return
        }
        isRunning = true
        defer { isRunning = false }
        let api = KugouMusicAPI(playbackCredentials: credentials)
        let day = Self.dayKey(Date())
        do {
            // 1. 今天的记录：概念版已经领过就不用再点。
            let record = try await api.signedGateway("/youth/month/vip/record", credentials: credentials)
            if !force, Self.conceptClaimed(in: record) {
                finish(.alreadyClaimed, "今日概念版 VIP 已领取", day: day)
                return
            }
            // 2. 领畅听 VIP。
            let daily = try await api.signedGateway("/youth/day/vip", credentials: credentials)
            guard Self.succeeded(daily) else {
                let reason = Self.errorText(daily)
                finish(.failed(reason), "领取畅听 VIP 失败：\(reason)", day: nil)
                return
            }
            // 3. 升级成概念版 VIP。
            if let upgrade = try? await api.signedGateway("/youth/day/vip/upgrade", credentials: credentials),
               Self.succeeded(upgrade) {
                finish(.upgraded, "今日已签到并升级概念版 VIP", day: day)
                return
            }
            finish(.claimed, "今日已签到领取畅听 VIP（升级概念版没成功）", day: day)
        } catch {
            finish(.failed(error.localizedDescription), "签到失败：\(error.localizedDescription)", day: nil)
        }
    }

    private func finish(_ outcome: Outcome, _ message: String, day: String?) {
        self.outcome = outcome
        self.message = message
        lastRun = Date()
        defaults.set(message, forKey: Keys.lastMessage)
        if let day { defaults.set(day, forKey: Keys.lastDay) }
    }

    /// Concept slot first; a plain KuGou login shares the same gateway.
    private func credentials() async -> [String: String]? {
        let pool = UnblockSessionPool.shared
        if let concept = pool.credentials(for: .kugouConcept), !(concept["token"] ?? "").isEmpty {
            return concept
        }
        if let plain = pool.credentials(for: .kugou), !(plain["token"] ?? "").isEmpty {
            return plain
        }
        return nil
    }

    // MARK: - Reading the answers

    /// KuGou answers with `status: 1`, `code: 200` or `error_code: 0`.
    static func succeeded(_ json: [String: Any]) -> Bool {
        if let status = number(json["status"]), status != 0 { return true }
        if let code = number(json["code"]), code == 200 { return true }
        if let code = number(json["error_code"]), code == 0 { return true }
        if let data = json["data"] as? [String: Any], !data.isEmpty { return true }
        return false
    }

    static func errorText(_ json: [String: Any]) -> String {
        for key in ["error_msg", "msg", "message", "info"] {
            if let text = json[key] as? String, !text.isEmpty { return text }
        }
        if let code = number(json["error_code"]), code != 0 { return "错误码 \(Int(code))" }
        if let code = number(json["code"]), code != 0 { return "错误码 \(Int(code))" }
        return "服务没有返回结果"
    }

    /// `sign_list` / `list` entries carry `vip_type`; `tvip` is the concept tier.
    static func conceptClaimed(in json: [String: Any]) -> Bool {
        for key in ["list", "sign_list"] {
            guard let items = json[key] as? [[String: Any]], let last = items.last else { continue }
            let type = (last["vip_type"] as? String)?.lowercased() ?? ""
            let received = number(last["receive_vip"]) ?? 1
            if type == "tvip", received != 0 { return true }
        }
        return false
    }

    private static func number(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let text = value as? String { return Double(text) }
        return nil
    }

    private static func dayKey(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
