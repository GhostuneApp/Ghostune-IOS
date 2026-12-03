import Foundation
import Observation

/// Looks for a newer Ghostune in the AltStore / SideStore source (`source.json` on `main`):
/// the same feed AltStore reads, so the app announces a version exactly when it can be installed.
@MainActor
@Observable
final class UpdateChecker {
    struct Release: Equatable {
        let version: String
        let build: String
        let notes: String
        let downloadURL: URL?
        let date: String
    }

    /// Set when the source holds a version newer than the one running.
    private(set) var available: Release?
    /// Asks the launch popup to show (once per new version).
    var showPopup = false

    private static let sourceURL = URL(string: "https://raw.githubusercontent.com/GhostuneApp/Ghostune-IOS/main/source.json")!
    static let releasesURL = URL(string: "https://github.com/GhostuneApp/Ghostune-IOS/releases/latest")!
    private static let seenKey = "update.popupSeenVersion"
    private var lastCheck: Date?

    var currentVersion: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }
    private var currentBuild: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0" }

    /// Called when the app becomes active; looks again at most every 30 minutes.
    func check() async {
        if let lastCheck, Date().timeIntervalSince(lastCheck) < 30 * 60 { return }
        lastCheck = Date()

        var request = URLRequest(url: Self.sourceURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let source = try? JSONDecoder().decode(Source.self, from: data),
              let app = source.apps.first(where: { $0.bundleIdentifier == "digital.wisk.ghostune" }) ?? source.apps.first,
              let latest = app.versions.max(by: { Self.isNewer($1.version, $1.buildVersion, than: $0.version, $0.buildVersion) })
        else { return }

        guard Self.isNewer(latest.version, latest.buildVersion, than: currentVersion, currentBuild) else {
            available = nil
            return
        }
        let release = Release(version: latest.version, build: latest.buildVersion ?? "",
                              notes: latest.localizedDescription ?? "",
                              downloadURL: latest.downloadURL.flatMap(URL.init(string:)),
                              date: latest.date ?? "")
        available = release
        // The popup shows once per version; the home banner stays until the update is installed.
        if UserDefaults.standard.string(forKey: Self.seenKey) != release.version {
            UserDefaults.standard.set(release.version, forKey: Self.seenKey)
            showPopup = true
        }
    }

    /// "1.10" > "1.9", then the build number when the versions are equal.
    nonisolated static func isNewer(_ v: String, _ b: String?, than cv: String, _ cb: String?) -> Bool {
        switch v.compare(cv, options: .numeric) {
        case .orderedDescending: return true
        case .orderedAscending: return false
        case .orderedSame: return (b ?? "0").compare(cb ?? "0", options: .numeric) == .orderedDescending
        }
    }

    // MARK: - source.json (only what is read)

    private struct Source: Decodable { let apps: [App] }
    private struct App: Decodable {
        let bundleIdentifier: String?
        let versions: [Version]
    }
    private struct Version: Decodable {
        let version: String
        let buildVersion: String?
        let date: String?
        let localizedDescription: String?
        let downloadURL: String?
    }
}
