import Foundation

/// Links shared to the app from the iOS share sheet (TikTok → Partager → Ghostune).
/// The share extension drops them here (shared App Group), the app imports them when it opens.
enum SharedInbox {
    /// The app group shared by the app and the share extension.
    /// AltStore / SideStore re-sign the app under the installer's Apple ID, which renames the group,
    /// and write the new name in the `ALTAppGroups` Info.plist key. Without it, the app and the
    /// extension would each look at a group the other one can't see.
    static let groupID: String = {
        let fallback = "group.digital.wisk.ghostune"
        func altGroup(_ info: [String: Any]?) -> String? {
            let groups = info?["ALTAppGroups"] as? [String] ?? []
            return groups.first { $0.hasPrefix(fallback) } ?? groups.first
        }
        if let g = altGroup(Bundle.main.infoDictionary) { return g }
        // In the share extension, Bundle.main is the .appex: also look at the containing app's Info.plist.
        if Bundle.main.bundleURL.pathExtension == "appex" {
            let appInfo = Bundle.main.bundleURL
                .deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Info.plist")
            if let g = altGroup(NSDictionary(contentsOf: appInfo) as? [String: Any]) { return g }
        }
        return fallback
    }()
    private static let key = "pendingLinks"
    /// URL the extension opens to bring the app to the front right away.
    static let importURL = URL(string: "tiktokplayer://import")!

    private static var defaults: UserDefaults? { UserDefaults(suiteName: groupID) }

    static func add(_ link: String) {
        guard let d = defaults else { return }
        var links = d.stringArray(forKey: key) ?? []
        if !links.contains(link) { links.append(link) }
        d.set(links, forKey: key)
    }

    /// Returns the waiting links and empties the inbox.
    static func drain() -> [String] {
        guard let d = defaults else { return [] }
        let links = d.stringArray(forKey: key) ?? []
        if !links.isEmpty { d.removeObject(forKey: key) }
        return links
    }
}
