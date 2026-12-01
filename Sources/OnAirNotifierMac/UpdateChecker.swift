import Foundation

// Numeric version like "1.0.10"; missing parts count as 0, so "1.0.10" == "1.0.10.0".
struct AppVersion: Comparable, CustomStringConvertible {
    let parts: [Int]

    init?(_ string: String) {
        var value = string.trimmingCharacters(in: .whitespacesAndNewlines)
        while let first = value.first, first == "v" || first == "V" {
            value.removeFirst()
        }
        let components = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(components.count) else { return nil }

        var parsed: [Int] = []
        for component in components {
            guard let number = Int(component), number >= 0 else { return nil }
            parsed.append(number)
        }
        while parsed.count < 4 {
            parsed.append(0)
        }
        parts = parsed
    }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        lhs.parts.lexicographicallyPrecedes(rhs.parts)
    }

    // Readable version: "1.0.10" (4th part only if set).
    var description: String {
        let shown = parts[3] > 0 ? parts : Array(parts.prefix(3))
        return shown.map(String.init).joined(separator: ".")
    }
}

// Result of a check for a new released version.
struct UpdateCheckResult {
    let installed: AppVersion
    let latest: AppVersion
    let downloadURL: URL

    var isUpdateAvailable: Bool {
        latest > installed
    }
}

enum UpdateCheckError: LocalizedError {
    case badResponse(Int)
    case invalidRelease(String)

    var errorDescription: String? {
        switch self {
        case let .badResponse(status): return "HTTP \(status)"
        case let .invalidRelease(detail): return detail
        }
    }
}

// Checks the latest release of OnAir Notifier for macOS on GitHub.
// Drafts and pre-releases are not considered (GitHub's "latest" endpoint skips them).
enum UpdateChecker {
    static let latestReleaseAPI = URL(string: "https://api.github.com/repos/LSC-Labs/OnAirNotifierMac/releases/latest")!
    static let releasesPage = URL(string: "https://github.com/LSC-Labs/OnAirNotifierMac/releases/latest")!

    // Version of the running app (CFBundleShortVersionString).
    static var installedVersion: AppVersion {
        let string = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0"
        return AppVersion(string) ?? AppVersion("0.0")!
    }

    private struct Release: Decodable {
        let tagName: String?
        let htmlURL: String?

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
        }
    }

    // Asks GitHub for the latest release. Throws if GitHub cannot be reached or the answer is invalid.
    static func check() async throws -> UpdateCheckResult {
        var request = URLRequest(url: latestReleaseAPI)
        request.timeoutInterval = 15
        // GitHub requires a User-Agent.
        request.setValue("OnAirNotifierMac/\(installedVersion)", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let httpResponse = response as? HTTPURLResponse, !(200..<300 ~= httpResponse.statusCode) {
            throw UpdateCheckError.badResponse(httpResponse.statusCode)
        }

        let release = try JSONDecoder().decode(Release.self, from: data)
        guard let tag = release.tagName else {
            throw UpdateCheckError.invalidRelease("Release without tag_name")
        }
        guard let latest = AppVersion(tag) else {
            throw UpdateCheckError.invalidRelease("Invalid version tag '\(tag)'")
        }
        let downloadURL = release.htmlURL.flatMap(URL.init(string:)) ?? releasesPage
        return UpdateCheckResult(installed: installedVersion, latest: latest, downloadURL: downloadURL)
    }
}
