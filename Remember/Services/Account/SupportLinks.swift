import Foundation

/// External support pages.
enum SupportLinks {
    /// The hosted privacy policy; Russian UI opens the Russian page.
    static func privacyPolicy(preferredLocalization: String?) -> URL {
        let path = preferredLocalization == "ru" ? "ru/privacy.html" : "privacy.html"
        return URL(string: "https://kirilltk.github.io/Remember/\(path)")!
    }
}
