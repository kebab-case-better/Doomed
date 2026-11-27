import Foundation
import UIKit
import WebKit

/// User-facing filter options. Serialized as JSON and handed to `filter.js`.
struct FilterSettings: Codable, Equatable {
    var hideReels = true
    var hideExplore = true
    var hideHomeFeed = false
    var hideShorts = true
    var blockAds = true
    var backgroundPlay = true

    private static let key = "filterSettings"

    init() {}

    // Settings saved by older versions miss newer keys: keep their values,
    // use defaults for the rest.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = FilterSettings()
        hideReels = try c.decodeIfPresent(Bool.self, forKey: .hideReels) ?? d.hideReels
        hideExplore = try c.decodeIfPresent(Bool.self, forKey: .hideExplore) ?? d.hideExplore
        hideHomeFeed = try c.decodeIfPresent(Bool.self, forKey: .hideHomeFeed) ?? d.hideHomeFeed
        hideShorts = try c.decodeIfPresent(Bool.self, forKey: .hideShorts) ?? d.hideShorts
        blockAds = try c.decodeIfPresent(Bool.self, forKey: .blockAds) ?? d.blockAds
        backgroundPlay = try c.decodeIfPresent(Bool.self, forKey: .backgroundPlay) ?? d.backgroundPlay
    }

    static func load() -> FilterSettings {
        guard
            let data = UserDefaults.standard.data(forKey: key),
            let settings = try? JSONDecoder().decode(FilterSettings.self, from: data)
        else { return FilterSettings() }
        return settings
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }

    var json: String {
        guard let data = try? JSONEncoder().encode(self) else { return "{}" }
        return String(decoding: data, as: UTF8.self)
    }
}

@MainActor
final class AppModel: ObservableObject {
    let instagram: WebViewStore
    let youtube: WebViewStore

    @Published var settings: FilterSettings {
        didSet {
            guard settings != oldValue else { return }
            settings.save()
            instagram.apply(settings)
            youtube.apply(settings)
        }
    }

    init() {
        let settings = FilterSettings.load()
        self.settings = settings
        instagram = WebViewStore(site: .instagram, settings: settings)
        youtube = WebViewStore(site: .youtube, settings: settings)

        // Network-level ad blocking must be ready before the first page load.
        Task {
            let rules = await AdBlockRules.compile()
            instagram.start(adRules: rules)
            youtube.start(adRules: rules)
        }

        observeAppLifecycle()
    }

    /// Lets filter.js resume a video that iOS paused when the app left the screen.
    private func observeAppLifecycle() {
        let center = NotificationCenter.default
        center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.callPages("__doomedWillBackground") }
        }
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.resumeInBackground() }
        }
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.callPages("__doomedDidForeground") }
        }
    }

    private func resumeInBackground() {
        guard settings.backgroundPlay else { return }
        // Keep the app alive a moment so the page can restart playback;
        // once audio plays, the "audio" background mode keeps it running.
        let task = UIApplication.shared.beginBackgroundTask(withName: "doomed-resume")
        callPages("__doomedDidBackground")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.callPages("__doomedDidBackground")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.callPages("__doomedDidBackground")
            if task != .invalid { UIApplication.shared.endBackgroundTask(task) }
        }
    }

    private func callPages(_ function: String) {
        let js = "window.\(function) && window.\(function)();"
        for store in [instagram, youtube] {
            store.webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    func store(for site: Site) -> WebViewStore {
        switch site {
        case .instagram: return instagram
        case .youtube: return youtube
        }
    }
}

/// Compiles `adblock.json` (WebKit content blocker format) once.
enum AdBlockRules {
    static func compile() async -> WKContentRuleList? {
        guard
            let url = Bundle.main.url(forResource: "adblock", withExtension: "json"),
            let json = try? String(contentsOf: url, encoding: .utf8)
        else { return nil }

        return await withCheckedContinuation { continuation in
            WKContentRuleListStore.default().compileContentRuleList(
                forIdentifier: "doomed-adblock",
                encodedContentRuleList: json
            ) { list, error in
                if let error {
                    print("Doomed: ad-block rules failed to compile: \(error)")
                }
                continuation.resume(returning: list)
            }
        }
    }
}
