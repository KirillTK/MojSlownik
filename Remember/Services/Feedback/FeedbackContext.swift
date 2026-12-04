import Foundation

/// Automatic, non-personal context sent with a feedback row (all values ASCII, at most 32 characters).
struct FeedbackContext: Encodable, Equatable, Sendable {
    struct Pair: Encodable, Equatable, Sendable {
        let term: String
        let translation: String
    }

    let appVersion: String
    let build: String
    let osVersion: String
    let deviceModel: String
    let locale: String
    let uiLanguage: String
    let pair: Pair?

    enum CodingKeys: String, CodingKey {
        case appVersion = "app_version", build, osVersion = "os_version", deviceModel = "device_model"
        case locale, uiLanguage = "ui_language", pair
    }

    static let maxValueLength = 32

    init(appVersion: String, build: String, osVersion: String, deviceModel: String, locale: String,
         uiLanguage: String, pair: Pair?) {
        self.appVersion = Self.sanitize(appVersion)
        self.build = Self.sanitize(build)
        self.osVersion = Self.sanitize(osVersion)
        self.deviceModel = Self.sanitize(deviceModel)
        self.locale = Self.sanitize(locale)
        self.uiLanguage = Self.sanitize(uiLanguage)
        self.pair = pair.map { Pair(term: Self.sanitize($0.term), translation: Self.sanitize($0.translation)) }
    }

    @MainActor
    static func current(pair: LanguagePair?, bundle: Bundle = .main, locale: Locale = .current) -> FeedbackContext {
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return FeedbackContext(
            appVersion: bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            build: bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown",
            osVersion: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            deviceModel: deviceModel(),
            locale: locale.identifier,
            uiLanguage: bundle.preferredLocalizations.first ?? "unknown",
            pair: pair.map { Pair(term: $0.term.code, translation: $0.translation.code) })
    }

    /// Hardware identifier such as "iPhone17,1"; the simulator reports the modelled device.
    static func deviceModel() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { buffer in
            String(decoding: buffer.prefix { $0 != 0 }, as: UTF8.self)
        }
    }

    /// ASCII only, at most 32 characters; anything else is dropped.
    static func sanitize(_ value: String) -> String {
        String(value.unicodeScalars.filter { $0.isASCII && $0.value >= 0x20 && $0.value < 0x7F }
            .prefix(maxValueLength).map(Character.init))
    }
}
