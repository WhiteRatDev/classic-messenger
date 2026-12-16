import XCTest
import ClassicMessengerPolicy

final class ClassicMessengerPolicyTests: XCTestCase {
    private func assertAllowed(_ url: String, appScheme: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(ClassicMessengerPolicy.evaluateExternalUrl(url, appScheme: appScheme), .allow, "expected \(url) to be allowed", file: file, line: line)
    }

    private func assertBlocked(_ url: String, _ reason: ClassicMessengerUrlBlockReason, appScheme: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(ClassicMessengerPolicy.evaluateExternalUrl(url, appScheme: appScheme), .block(reason), "expected \(url) to be blocked with \(reason)", file: file, line: line)
    }

    // MARK: - Ordinary links stay working

    func testTelegramProfileAndPostLinksAreAllowed() {
        self.assertAllowed("https://t.me/durov")
        self.assertAllowed("https://t.me/durov/123")
        self.assertAllowed("https://t.me/+abc123")
        self.assertAllowed("https://telegram.me/durov")
        self.assertAllowed("HTTPS://T.ME/durov")
    }

    func testOrdinaryWebLinksAreAllowed() {
        self.assertAllowed("https://example.com/path?q=1")
        self.assertAllowed("http://example.com")
        self.assertAllowed("example.com")
        self.assertAllowed("https://telegra.ph/Some-Page-01-01")
    }

    func testOrdinaryDeepLinksAreAllowed() {
        self.assertAllowed("tg://resolve?domain=durov")
        self.assertAllowed("tg://resolve?domain=bot&start=payload")
        self.assertAllowed("tg://join?invite=abc")
        self.assertAllowed("tg://msg?text=hi")
        self.assertAllowed("tg:resolve?domain=durov")
        self.assertAllowed("tg://settings")
    }

    func testSystemHandOffSchemesAreAllowed() {
        self.assertAllowed("mailto:someone@example.com")
        self.assertAllowed("tel:+15551234567")
    }

    func testAppSchemeIsAllowedWhenConfigured() {
        self.assertAllowed("myapp://chat", appScheme: "myapp")
        self.assertBlocked("myapp://chat", .unsupportedScheme("myapp"))
    }

    // MARK: - Mini App launches are blocked

    func testStartAppQueryIsBlocked() {
        self.assertBlocked("tg://resolve?domain=somebot&startapp=payload", .miniAppLaunch)
        self.assertBlocked("https://t.me/somebot?startapp=payload", .miniAppLaunch)
        self.assertBlocked("https://t.me/somebot/someapp?startapp", .miniAppLaunch)
        self.assertBlocked("https://telegram.me/somebot?startapp=", .miniAppLaunch)
    }

    func testAppNameQueryIsBlocked() {
        self.assertBlocked("tg://resolve?domain=somebot&appname=someapp", .miniAppLaunch)
        self.assertBlocked("https://t.me/somebot?appname=someapp", .miniAppLaunch)
    }

    func testQueryKeyMatchingIsCaseInsensitive() {
        self.assertBlocked("https://t.me/somebot?StartApp=payload", .miniAppLaunch)
    }

    func testStartAppOnANonTelegramHostIsNotTreatedAsAMiniApp() {
        // Only Telegram's own resolver understands the marker, so a stranger's query string stays a
        // plain web link.
        self.assertAllowed("https://example.com/page?startapp=payload")
    }

    // MARK: - Unknown schemes fail closed

    func testUnknownSchemesAreBlocked() {
        self.assertBlocked("ftp://example.com/file", .unsupportedScheme("ftp"))
        self.assertBlocked("myapp://open", .unsupportedScheme("myapp"))
        self.assertBlocked("file:///etc/passwd", .unsupportedScheme("file"))
        self.assertBlocked("itms-services://?action=download-manifest", .unsupportedScheme("itms-services"))
    }

    func testMalformedInputIsBlocked() {
        self.assertBlocked("", .malformedUrl)
        self.assertBlocked("   ", .malformedUrl)
    }

    // MARK: - The architectural kill switch

    func testMiniAppsAreDisabled() {
        XCTAssertFalse(ClassicMessengerPolicy.miniAppsEnabled)
    }

    func testLiquidGlassIsDisabled() {
        XCTAssertFalse(ClassicMessengerPolicy.liquidGlassEnabled)
        XCTAssertTrue(ClassicMessengerPolicy.blocksLiquidGlass)
    }

    func testA11PowerSavingIsEnabled() {
        XCTAssertTrue(ClassicMessengerPolicy.a11PowerSavingEnabled)
    }

    func testEveryWebViewLaunchKindIsBlocked() {
        XCTAssertTrue(ClassicMessengerPolicy.blocksLaunch(.botApp))
        XCTAssertTrue(ClassicMessengerPolicy.blocksLaunch(.game))
        XCTAssertTrue(ClassicMessengerPolicy.blocksLaunch(.webApp))
    }

    func testBlockedMessagesAreUserFacing() {
        XCTAssertTrue(ClassicMessengerPolicy.miniAppsDisabledText.contains("disabled"))
        XCTAssertFalse(ClassicMessengerPolicy.blockedText(for: .miniAppLaunch).isEmpty)
        XCTAssertFalse(ClassicMessengerPolicy.blockedText(for: .unsupportedScheme("ftp")).isEmpty)
        XCTAssertFalse(ClassicMessengerPolicy.blockedText(for: .malformedUrl).isEmpty)
    }
}
