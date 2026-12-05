import Foundation

enum SharedConfiguration {
    // Change this and both entitlements to the same registered App Group.
    static let group = "group.com.example.aismartkeyboard"
    static let backendKey = "backendURL"
    static var defaults: UserDefaults? { UserDefaults(suiteName: group) }

    static func endpoint(from value: String) -> URL? {
        guard let url = URL(string: value.trimmingCharacters(in: .whitespacesAndNewlines)),
              url.scheme?.lowercased() == "https", url.host != nil,
              url.user == nil, url.password == nil, url.query == nil, url.fragment == nil else { return nil }
        return url.appendingPathComponent("v1/transform")
    }
}
