//
//  UpdateChecker.swift
//  winman
//

import Foundation

// Checks GitHub for a newer release about once a day. The check runs at launch
// and then hourly, but skips the request if the last successful check was less
// than a day ago. A failed check is simply tried again an hour later.
final class UpdateChecker {

    struct Release {
        let version: String
        let url: URL
    }

    private static let latestReleaseURL = URL(string: "https://api.github.com/repos/jmpridgen/winman/releases/latest")!
    private static let checkInterval: TimeInterval = 24 * 60 * 60
    private static let lastCheckKey = "lastUpdateCheck"
    private static let latestVersionKey = "latestReleaseVersion"
    private static let latestURLKey = "latestReleaseURL"

    // Called on the main thread after each successful check.
    var onChange: (() -> Void)?
    private var timer: Timer?

    // The newest release on GitHub, if it is newer than this copy of winman.
    var availableRelease: Release? {
        let defaults = UserDefaults.standard
        guard var version = defaults.string(forKey: Self.latestVersionKey),
              let url = defaults.string(forKey: Self.latestURLKey).flatMap(URL.init(string:)) else { return nil }
        if version.hasPrefix("v") { version.removeFirst() }
        let current = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0"
        guard version.compare(current, options: .numeric) == .orderedDescending else { return nil }
        return Release(version: version, url: url)
    }

    func start() {
        check()
        timer = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in
            self?.check()
        }
    }

    private struct LatestRelease: Decodable {
        let tag_name: String
        let html_url: String
    }

    private func check() {
        if let last = UserDefaults.standard.object(forKey: Self.lastCheckKey) as? Date,
           Date().timeIntervalSince(last) < Self.checkInterval { return }

        var request = URLRequest(url: Self.latestReleaseURL, timeoutInterval: 30)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: request) { [weak self] data, response, _ in
            guard let data,
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let release = try? JSONDecoder().decode(LatestRelease.self, from: data) else { return }
            DispatchQueue.main.async {
                let defaults = UserDefaults.standard
                defaults.set(Date(), forKey: Self.lastCheckKey)
                defaults.set(release.tag_name, forKey: Self.latestVersionKey)
                defaults.set(release.html_url, forKey: Self.latestURLKey)
                self?.onChange?()
            }
        }.resume()
    }
}
