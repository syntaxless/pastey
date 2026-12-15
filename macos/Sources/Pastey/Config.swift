import Foundation
import Security

/// Upload address lives in UserDefaults, the secret key in the Keychain.
enum Config {
    private static let urlKey = "uploadURL"
    private static let service = "com.itschefff.pastey.menubar"
    private static let account = "uploadKey"

    /// Accepts the full "iPhone shortcut address" from Pastey's Settings page
    /// (https://host/share.php?key=…) or just a site address plus a separate key.
    /// Returns an error message, or nil when saved.
    @discardableResult
    static func save(address: String, key: String) -> String? {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard var comps = URLComponents(string: trimmed.contains("://") ? trimmed : "https://" + trimmed),
              let host = comps.host, !host.isEmpty else { return "That address doesn't look right." }
        var k = key.trimmingCharacters(in: .whitespacesAndNewlines)
        if k.isEmpty, let q = comps.queryItems?.first(where: { $0.name == "key" })?.value { k = q }
        if k.isEmpty { return "Paste the full address from Pastey's Settings page, or fill in the key." }
        comps.queryItems = nil
        comps.fragment = nil
        if !comps.path.hasSuffix("share.php") {
            comps.path = (comps.path.hasSuffix("/") ? comps.path : comps.path + "/") + "share.php"
        }
        guard let url = comps.url else { return "That address doesn't look right." }
        UserDefaults.standard.set(url.absoluteString, forKey: urlKey)
        setKey(k)
        return nil
    }

    static var uploadURL: URL? {
        UserDefaults.standard.string(forKey: urlKey).flatMap(URL.init(string:))
    }

    static var isConfigured: Bool { uploadURL != nil && key != nil }

    static var key: String? {
        let q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var out: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }

    private static func setKey(_ k: String) {
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = Data(k.utf8)
        SecItemAdd(add as CFDictionary, nil)
    }
}
