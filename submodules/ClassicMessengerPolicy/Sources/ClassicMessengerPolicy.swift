import Foundation

/// The verdict the router reaches for one incoming URL.
public enum ClassicMessengerUrlDecision: Equatable {
    case allow
    case block(ClassicMessengerUrlBlockReason)
}

/// Why the router refused a URL. Both reasons fail closed: an unrecognised scheme or a Mini App
/// launch marker never reaches a WebView, a Safari sheet or an arbitrary app.
public enum ClassicMessengerUrlBlockReason: Equatable {
    /// The URL asks Telegram to start a Mini App (`?startapp=`, `?appname=`).
    case miniAppLaunch
    /// The URL's scheme is not one Classic Messenger hands to Telegram or to the system.
    case unsupportedScheme(String)
    /// The string is not a URL at all.
    case malformedUrl
}

/// The kinds of WebView-backed launch Classic Messenger refuses.
public enum ClassicMessengerLaunchKind: Equatable {
    /// `t.me/<bot>/<app>`, `tg://resolve?startapp=...`, a bot's "Open app" button.
    case botApp
    /// A game, which Telegram renders in a WebView.
    case game
    /// Any other Web App: in-chat web-app buttons, attachment-menu bots, profile settings.
    case webApp
}

/// Classic Messenger's external-URL and Web App policy.
///
/// Mini Apps are disabled in this build at the architectural level: every factory that can create
/// a `WebAppController` (or the legacy `GameController`) consults `blocksLaunch`, and the URL router
/// consults `evaluateExternalUrl` before it hands a link to Telegram's resolver. The policy is a
/// pure function of the URL so that it can be unit-tested without UIKit.
public enum ClassicMessengerPolicy {
    /// The single switch that turns Mini Apps off. It is a `let` on purpose: no runtime settings,
    /// no server configuration and no debug flag can turn it back on.
    public static let miniAppsEnabled = false

    /// The single switch that turns Telegram's liquid-glass surfaces off. Like `miniAppsEnabled` it
    /// is a `let`: the UI modules read it and draw plain, opaque surfaces instead, so no theme,
    /// debug setting or server value can bring the glass back.
    public static let liquidGlassEnabled = false

    /// Whether liquid-glass surfaces (and the shader animations that go with them) are refused.
    public static var blocksLiquidGlass: Bool {
        return !self.liquidGlassEnabled
    }

    /// The single switch that pins Telegram's own Power Saving profile to "Always" for the
    /// iPhone 8 Plus (A11). Like the switches above it is a `let`: `EnergyUsageSettings` forces
    /// the power-saving profile on every read, so video/GIF autoplay, sticker and emoji looping,
    /// full translucency/blur, background work extension and background autodownload stay off
    /// regardless of stored settings, the premium import or the Settings switches.
    public static let a11PowerSavingEnabled = true

    /// Schemes the app may route. `http`/`https` reach Safari or Telegram's own web pages,
    /// `tg` (and the app-specific scheme) reach the deep-link resolver, and `tel`, `mailto` and
    /// `calshow` are ordinary system hand-offs.
    public static let allowedSchemes: Set<String> = [
        "http", "https", "tg", "tel", "mailto", "calshow"
    ]

    /// Query keys with which a Telegram link asks for a Mini App launch.
    public static let miniAppQueryKeys: Set<String> = [
        "startapp", "appname"
    ]

    /// Hosts whose links Telegram itself resolves. Only these are checked for Mini App markers:
    /// a stranger's `?startapp=` means nothing to the resolver.
    public static let telegramLinkHosts: Set<String> = [
        "t.me", "telegram.me", "telegram.dog", "telegra.ph"
    ]

    /// The text every blocked launch shows. Kept here so that all call sites agree.
    public static let miniAppsDisabledText = "Mini Apps are disabled in Classic Messenger. Bots, channels and groups keep working in normal chats."

    public static func blockedText(for reason: ClassicMessengerUrlBlockReason) -> String {
        switch reason {
        case .miniAppLaunch:
            return self.miniAppsDisabledText
        case .unsupportedScheme:
            return "Classic Messenger blocked this link: its scheme is not supported."
        case .malformedUrl:
            return "Classic Messenger blocked this link: it is not a valid URL."
        }
    }

    /// Whether a WebView-backed launch must be refused. True for every kind while
    /// `miniAppsEnabled` is false.
    public static func blocksLaunch(_ kind: ClassicMessengerLaunchKind) -> Bool {
        if self.miniAppsEnabled {
            return false
        }
        switch kind {
        case .botApp, .game, .webApp:
            return true
        }
    }

    /// The router's single decision point for incoming URLs.
    ///
    /// - Parameters:
    ///   - rawUrl: the string from the pasteboard, a tapped link, a notification or a deep link.
    ///   - appScheme: the app-specific scheme from the build configuration (Telegram uses `tg`).
    public static func evaluateExternalUrl(_ rawUrl: String, appScheme: String? = nil) -> ClassicMessengerUrlDecision {
        let trimmed = rawUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return .block(.malformedUrl)
        }

        // Telegram opens scheme-less strings as web addresses; do the same before judging them.
        let prepared = self.preparedUrlString(trimmed, appScheme: appScheme)
        guard let components = URLComponents(string: prepared) else {
            return .block(.malformedUrl)
        }
        guard let scheme = components.scheme?.lowercased(), !scheme.isEmpty else {
            return .block(.malformedUrl)
        }

        var allowed = self.allowedSchemes
        if let appScheme = appScheme?.lowercased(), !appScheme.isEmpty {
            allowed.insert(appScheme)
        }
        guard allowed.contains(scheme) else {
            return .block(.unsupportedScheme(scheme))
        }

        if self.isMiniAppLaunch(components: components, scheme: scheme) {
            return .block(.miniAppLaunch)
        }

        return .allow
    }

    /// Adds the scheme Telegram's external-URL opener would add, so `example.com` and
    /// `https://example.com` are judged the same way. Deep links without `//` (`tg:resolve?...`)
    /// keep their scheme.
    private static func preparedUrlString(_ url: String, appScheme: String?) -> String {
        let lowercased = url.lowercased()
        if lowercased.contains("://") {
            return url
        }
        var schemePrefixes = ["mailto:", "tel:", "calshow:", "tg:"]
        if let appScheme = appScheme?.lowercased(), !appScheme.isEmpty {
            schemePrefixes.append(appScheme + ":")
        }
        for prefix in schemePrefixes {
            if lowercased.hasPrefix(prefix) {
                return url
            }
        }
        return "https://" + url
    }

    private static func isMiniAppLaunch(components: URLComponents, scheme: String) -> Bool {
        let isTelegramScheme = scheme == "tg" || scheme == "telegram"
        let host = components.host?.lowercased()
        let isTelegramHost = host.map { self.telegramLinkHosts.contains($0) } ?? false
        guard isTelegramScheme || isTelegramHost else {
            return false
        }

        for item in components.queryItems ?? [] {
            if self.miniAppQueryKeys.contains(item.name.lowercased()) {
                return true
            }
        }

        return false
    }
}
