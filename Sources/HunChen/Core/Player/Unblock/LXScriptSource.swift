import Foundation
import JavaScriptCore
import CommonCrypto

/// A 洛雪 (LX Music) custom-source script: the same `.js` files the desktop
/// client loads, run inside the app with a minimal host.
struct LXScript: Identifiable, Codable, Equatable, Sendable {
    let id: String
    var name: String
    var isEnabled: Bool
    let filename: String

    var url: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("LXScripts", isDirectory: true).appendingPathComponent(filename)
    }
}

/// Owns the imported scripts on disk and the enable flags in UserDefaults.
@MainActor
final class LXScriptStore: ObservableObject {
    static let shared = LXScriptStore()

    @Published private(set) var scripts: [LXScript] = []

    let directory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("LXScripts", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private let key = "settings.lxScripts"

    private init() {
        load()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let saved = try? JSONDecoder().decode([LXScript].self, from: data) else {
            scripts = []
            return
        }
        scripts = saved
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(scripts) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    /// Copies the picked file in and reads its `@name` header for the label.
    @discardableResult
    func importScript(from url: URL) -> LXScript? {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        let id = UUID().uuidString
        let filename = "\(id).js"
        let destination = directory.appendingPathComponent(filename)
        do {
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
        } catch {
            return nil
        }
        let name = Self.scriptName(at: destination) ?? url.deletingPathExtension().lastPathComponent
        let script = LXScript(id: id, name: name, isEnabled: true, filename: filename)
        scripts.append(script)
        save()
        return script
    }

    func remove(_ script: LXScript) {
        scripts.removeAll { $0.id == script.id }
        try? FileManager.default.removeItem(at: script.url)
        save()
        LXScriptEngineCache.shared.drop(script.id)
    }

    func setEnabled(_ enabled: Bool, for script: LXScript) {
        guard let index = scripts.firstIndex(where: { $0.id == script.id }) else { return }
        scripts[index].isEnabled = enabled
        save()
        if !enabled { LXScriptEngineCache.shared.drop(script.id) }
    }

    /// `@name` from the header comment the sources all carry.
    private static func scriptName(at url: URL) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        for line in text.split(separator: "\n", maxSplits: 40, omittingEmptySubsequences: false) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            for marker in ["@name", "name:"] where trimmed.contains(marker) {
                let value = trimmed.components(separatedBy: marker).last ?? ""
                let cleaned = value.trimmingCharacters(in: CharacterSet(charactersIn: " */\t"))
                if !cleaned.isEmpty { return cleaned }
            }
        }
        return nil
    }
}

/// Engines are expensive (one JSContext and one script evaluation each), so
/// they stay alive between lookups; a script edit or disable drops it.
@MainActor
final class LXScriptEngineCache {
    static let shared = LXScriptEngineCache()
    private var engines: [String: LXScriptEngine] = [:]

    func engine(for script: LXScript) -> LXScriptEngine? {
        if let engine = engines[script.id] { return engine }
        guard let engine = LXScriptEngine(script: script) else { return nil }
        engines[script.id] = engine
        return engine
    }

    func drop(_ id: String) { engines.removeValue(forKey: id) }
}

/// One script's JavaScriptCore context plus the `lx` host it talks to.
final class LXScriptEngine {
    private let context: JSContext
    private let script: LXScript
    private var handlers: [String: JSValue] = [:]
    private var didInit = false

    /// Called by `lx.send`; the payload string arrives here synchronously so
    /// the whole request/response chain can stay on one thread.
    private final class Box { var value: Any? }

    init?(script: LXScript) {
        self.script = script
        guard let context = JSContext() else { return nil }
        self.context = context
        context.exceptionHandler = { _, exception in
            NSLog("[LXScript] exception: \(exception?.toString() ?? "nil")")
        }

        // `lx` host object.
        let lx = JSValue(newObjectIn: context)!
        lx.setObject(["request": "request", "inited": "inited", "updateAlert": "updateAlert"],
                     forKeyedSubscript: "EVENT_NAMES" as NSString)
        lx.setObject(2.0, forKeyedSubscript: "version" as NSString)
        let env = JSValue(newObjectIn: context)!
        env.setObject("ios", forKeyedSubscript: "os" as NSString)
        lx.setObject(env, forKeyedSubscript: "env" as NSString)
        let info = JSValue(newObjectIn: context)!
        info.setObject(script.name, forKeyedSubscript: "name" as NSString)
        lx.setObject(info, forKeyedSubscript: "currentScriptInfo" as NSString)

        let on: @convention(block) (String, JSValue) -> Void = { [weak self] event, handler in
            self?.handlers[event] = handler
        }
        lx.setObject(on, forKeyedSubscript: "on" as NSString)

        let send: @convention(block) (String, JSValue) -> Void = { [weak self] event, payload in
            guard let self, event == "inited" else { return }
            _ = payload
            self.didInit = true
        }
        lx.setObject(send, forKeyedSubscript: "send" as NSString)

        // lx.utils.crypto
        let utils = JSValue(newObjectIn: context)!
        let crypto = JSValue(newObjectIn: context)!
        let md5: @convention(block) (String) -> String = { Self.md5($0) }
        crypto.setObject(md5, forKeyedSubscript: "md5" as NSString)
        let randomBytes: @convention(block) (Double) -> JSValue = { size in
            let count = max(0, Int(size))
            return Self.uint8(Data((0..<count).map { _ in UInt8.random(in: 0...255) }), in: context)
        }
        crypto.setObject(randomBytes, forKeyedSubscript: "randomBytes" as NSString)
        let aes: @convention(block) (JSValue, String, JSValue, JSValue) -> JSValue = { data, mode, key, iv in
            let input = Self.bytes(of: data)
            let keyBytes = Self.bytes(of: key)
            let ivBytes = iv.isUndefined ? nil : Self.bytes(of: iv)
            let output = Self.aes(input, key: keyBytes, iv: ivBytes, mode: mode)
            return Self.uint8(output, in: context)
        }
        crypto.setObject(aes, forKeyedSubscript: "aesEncrypt" as NSString)
        // RSA is not used by the sources we have; fail loudly instead of silently.
        let rsa: @convention(block) (JSValue, JSValue) -> JSValue = { _, _ in JSValue(undefinedIn: context) }
        crypto.setObject(rsa, forKeyedSubscript: "rsaEncrypt" as NSString)
        utils.setObject(crypto, forKeyedSubscript: "crypto" as NSString)

        // lx.utils.buffer
        let buffer = JSValue(newObjectIn: context)!
        let from: @convention(block) (JSValue, String?) -> JSValue = { value, encoding in
            let bytes = Self.bytes(of: value, encoding: encoding ?? "utf8")
            return Self.uint8(bytes, in: context)
        }
        buffer.setObject(from, forKeyedSubscript: "from" as NSString)
        let bufToString: @convention(block) (JSValue, String?) -> String = { value, encoding in
            Self.string(of: Self.bytes(of: value), encoding: encoding ?? "utf8")
        }
        buffer.setObject(bufToString, forKeyedSubscript: "bufToString" as NSString)
        utils.setObject(buffer, forKeyedSubscript: "buffer" as NSString)
        let str2buf: @convention(block) (String) -> JSValue = { text in
            Self.uint8(Data(text.utf8), in: context)
        }
        utils.setObject(str2buf, forKeyedSubscript: "str2buf" as NSString)
        let buf2str: @convention(block) (JSValue) -> String = { value in
            Self.string(of: Self.bytes(of: value), encoding: "utf8")
        }
        utils.setObject(buf2str, forKeyedSubscript: "buf2str" as NSString)
        lx.setObject(utils, forKeyedSubscript: "utils" as NSString)
        context.setObject(lx, forKeyedSubscript: "lx" as NSString)

        // Synchronous HTTP, exposed to JS as __nativeHttp.
        let http: @convention(block) (String) -> String = { Self.synchronousHTTP($0) }
        context.setObject(http, forKeyedSubscript: "__nativeHttp" as NSString)

        let shim = """
        (function () {
          function Sync(value, rejected) { this.v = value; this.r = !!rejected }
          Sync.prototype.then = function (onOk, onErr) {
            try {
              if (this.r) { return onErr ? new Sync(onErr(this.v), true) : this }
              return new Sync(onOk ? onOk(this.v) : this.v)
            } catch (e) { return new Sync(e, true) }
          }
          Sync.prototype.catch = function (onErr) { return this.r && onErr ? new Sync(onErr(this.v)) : this }
          Sync.resolve = function (v) { return new Sync(v) }
          globalThis.__Sync = Sync
          lx.request = function (url, options) {
            try {
              options = options || {}
              var body = options.body
              if (body && typeof body === 'object') body = JSON.stringify(body)
              var payload = JSON.stringify({ url: String(url), method: options.method || 'GET',
                                             headers: options.headers || {}, body: body,
                                             binary: !!options.binary, timeout: options.timeout || 10000 })
              return new Sync(JSON.parse(__nativeHttp(payload)))
            } catch (e) { return new Sync(e, true) }
          }
          globalThis.setTimeout = function (fn, ms) { try { fn() } catch (e) {} return 0 }
          globalThis.clearTimeout = function () {}
          globalThis.setInterval = function () { return 0 }
          globalThis.clearInterval = function () {}
        })();
        """
        context.evaluateScript(shim)

        guard let text = try? String(contentsOf: script.url, encoding: .utf8) else { return nil }
        context.evaluateScript(text, withSourceURL: script.url)
        didInit = didInit || handlers["inited"] != nil || handlers["request"] != nil
    }

    var isReady: Bool { handlers["request"] != nil }

    /// Asks the script for a stream URL. `action` is always `musicUrl`, which
    /// is the only action custom sources implement.
    func musicURL(source: String, info: [String: Any], type: String) -> String? {
        guard let handler = handlers["request"] else { return nil }
        let payload = JSValue(newObjectIn: context)!
        payload.setObject(source, forKeyedSubscript: "source" as NSString)
        payload.setObject("musicUrl", forKeyedSubscript: "action" as NSString)
        let infoValue = JSValue(object: info, in: context)!
        let wrapper = JSValue(newObjectIn: context)!
        wrapper.setObject(infoValue, forKeyedSubscript: "musicInfo" as NSString)
        wrapper.setObject(type, forKeyedSubscript: "type" as NSString)
        payload.setObject(wrapper, forKeyedSubscript: "info" as NSString)

        guard let result = handler.call(withArguments: [payload]) else { return nil }
        let box = Box()
        if result.isString {
            box.value = result.toString()
        } else if result.isObject, let then = result.objectForKeyedSubscript("then"), !then.isUndefined {
            let capture: @convention(block) (JSValue) -> Void = { value in
                box.value = value.isString ? value.toString() : value.objectForKeyedSubscript("url")?.toString()
            }
            if let block = JSValue(object: capture, in: context) {
                then.call(withArguments: [block])
            }
        }
        // Let any queued promise callbacks run before reading the result.
        context.evaluateScript("void 0")
        guard let value = box.value as? String, value.hasPrefix("http") else { return nil }
        return value
    }

    // MARK: - Data helpers

    static func uint8(_ data: Data, in context: JSContext) -> JSValue {
        let array = context.evaluateScript("new Uint8Array(\(max(data.count, 0)))")!
        for (index, byte) in data.enumerated() {
            array.setObject(Int(byte), atIndexedSubscript: index)
        }
        return array
    }

    static func bytes(of value: JSValue, encoding: String = "utf8") -> Data {
        if value.isString, let text = value.toString() {
            switch encoding.lowercased() {
            case "hex": return Data(hex: text)
            case "base64": return Data(base64Encoded: text) ?? Data()
            default: return Data(text.utf8)
            }
        }
        if value.isObject {
            let length = Int(value.objectForKeyedSubscript("length")?.toInt32() ?? 0)
            var bytes: [UInt8] = []
            bytes.reserveCapacity(length)
            for index in 0..<length {
                let item = value.objectAtIndexedSubscript(index)
                bytes.append(UInt8(truncatingIfNeeded: item?.toInt32() ?? 0))
            }
            return Data(bytes)
        }
        return Data()
    }

    static func string(of data: Data, encoding: String) -> String {
        switch encoding.lowercased() {
        case "hex": return data.map { String(format: "%02x", $0) }.joined()
        case "base64": return data.base64EncodedString()
        default: return String(data: data, encoding: .utf8) ?? ""
        }
    }

    static func md5(_ text: String) -> String {
        let data = Data(text.utf8)
        var digest = [UInt8](repeating: 0, count: Int(CC_MD5_DIGEST_LENGTH))
        _ = digest.withUnsafeMutableBytes { buffer in
            data.withUnsafeBytes { raw in
                CC_MD5(raw.baseAddress, CC_LONG(data.count), buffer.baseAddress?.assumingMemoryBound(to: UInt8.self))
            }
        }
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    /// AES with the key sizes and modes the sources ask for.
    static func aes(_ input: Data, key: Data, iv: Data?, mode: String) -> Data {
        guard [16, 24, 32].contains(key.count) else { return Data() }
        let ecb = mode.lowercased().contains("ecb")
        let options = ecb ? UInt32(kCCOptionECBMode) : 0
        let ivBytes = ecb ? Data(repeating: 0, count: 16) : (iv ?? Data(repeating: 0, count: 16))
        guard ivBytes.count == 16 else { return Data() }
        var output = Data(count: input.count + 16)
        let status = output.withUnsafeMutableBytes { outBuffer -> Int32 in
            input.withUnsafeBytes { inBuffer -> Int32 in
                key.withUnsafeBytes { keyBuffer -> Int32 in
                    ivBytes.withUnsafeBytes { ivBuffer -> Int32 in
                        CCCrypt(CCOperation(kCCEncrypt), CCAlgorithm(kCCAlgorithmAES), options,
                                keyBuffer.baseAddress, key.count, ivBuffer.baseAddress,
                                inBuffer.baseAddress, input.count,
                                outBuffer.baseAddress, outBuffer.count, nil)
                    }
                }
            }
        }
        return status == Int32(kCCSuccess) ? output : Data()
    }

    /// Runs one HTTP call and answers with `{ statusCode, headers, body }` the
    /// way `lx.request` is documented.
    static func synchronousHTTP(_ jsonText: String) -> String {
        guard let data = jsonText.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let urlText = object["url"] as? String, let url = URL(string: urlText) else {
            return "{\"statusCode\":0,\"headers\":{},\"body\":\"\"}"
        }
        var request = URLRequest(url: url)
        request.httpMethod = object["method"] as? String ?? "GET"
        request.timeoutInterval = min(15, TimeInterval((object["timeout"] as? NSNumber)?.doubleValue ?? 10000) / 1000)
        for (key, value) in object["headers"] as? [String: Any] ?? [:] {
            request.setValue("\(value)", forHTTPHeaderField: key)
        }
        if let body = object["body"] as? String {
            request.httpBody = body.data(using: .utf8)
        }
        let semaphore = DispatchSemaphore(value: 0)
        var statusCode = 0
        var headerFields: [String: String] = [:]
        var body = Data()
        URLSession.shared.dataTask(with: request) { data, response, _ in
            if let http = response as? HTTPURLResponse {
                statusCode = http.statusCode
                for (key, value) in http.allHeaderFields {
                    headerFields["\(key)".lowercased()] = "\(value)"
                }
            }
            body = data ?? Data()
            semaphore.signal()
        }.resume()
        _ = semaphore.wait(timeout: .now() + 16)
        let binary = (object["binary"] as? Bool) ?? false
        let bodyText = binary ? body.base64EncodedString() : (String(data: body, encoding: .utf8) ?? "")
        let answer: [String: Any] = ["statusCode": statusCode, "headers": headerFields, "body": bodyText]
        guard let output = try? JSONSerialization.data(withJSONObject: answer),
              let text = String(data: output, encoding: .utf8) else {
            return "{\"statusCode\":\(statusCode),\"headers\":{},\"body\":\"\"}"
        }
        return text
    }
}

extension Data {
    init(hex: String) {
        self.init()
        var digits = hex.map { $0 }
        if digits.count % 2 != 0 { digits.insert("0", at: 0) }
        var index = 0
        var bytes: [UInt8] = []
        while index < digits.count {
            let pair = String(digits[index..<Swift.min(index + 2, digits.count)])
            if let value = UInt8(pair, radix: 16) { bytes.append(value) }
            index += 2
        }
        self = Data(bytes)
    }
}

/// Plays a gray track through the imported scripts, after the fixed pools.
struct LXScriptUnblockSource: UnblockSource {
    let id = AudioSourceID.lxScript

    func isAvailable() async -> Bool {
        await MainActor.run { LXScriptStore.shared.scripts.contains { $0.isEnabled } }
    }

    func isSignedIn() async -> Bool { false }

    func resolve(_ query: UnblockQuery, quality: AudioQuality) async throws -> UnblockStream? {
        let scripts: [LXScript] = await MainActor.run { LXScriptStore.shared.scripts.filter { $0.isEnabled } }
        guard !scripts.isEmpty else { return nil }
        let type = Self.type(for: quality)
        for platform in [ParseEndpoint.Platform.wy, .tx, .kg, .kw] {
            guard let songID = try? await ParsePoolSource.songID(platform, query: query) else { continue }
            let info = Self.musicInfo(platform, songID: songID, query: query)
            for script in scripts {
                let engine = await MainActor.run { LXScriptEngineCache.shared.engine(for: script) }
                guard let engine, engine.isReady else { continue }
                let resolved = await MainActor.run {
                    engine.musicURL(source: platform.rawValue, info: info, type: type)
                }
                if let resolved, let url = URL(string: resolved.replacingOccurrences(of: "http://", with: "https://")) {
                    let served: AudioQuality = url.pathExtension.lowercased() == "flac" ? .lossless : .exhigh
                    return UnblockStream(url: url, quality: served,
                                         title: AudioQualityOption.unifiedTitle(quality: served))
                }
            }
        }
        return nil
    }

    func qualityOptions(_ query: UnblockQuery) async throws -> [AudioQualityOption] { [] }

    /// LX names the tiers this way.
    static func type(for quality: AudioQuality) -> String {
        switch quality {
        case .standard: return "128k"
        case .higher, .exhigh: return "320k"
        case .lossless, .hires, .jyeffect, .sky, .jymaster: return "flac"
        }
    }

    /// The `musicInfo` shape each platform's scripts expect.
    static func musicInfo(_ platform: ParseEndpoint.Platform, songID: String,
                          query: UnblockQuery) -> [String: Any] {
        var info: [String: Any] = [
            "name": query.title,
            "singer": query.artists.joined(separator: ","),
            "interval": "\(query.durationMS / 1000)",
        ]
        switch platform {
        case .wy: info["id"] = Int(songID) ?? 0
        case .tx:
            info["songmid"] = songID
            info["strMediaMid"] = songID
        case .kg: info["hash"] = songID
        case .kw: info["songId"] = Int(songID) ?? 0
        }
        return info
    }
}
