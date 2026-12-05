import Foundation

// MARK: - Config
//
// Copy Config.secret.swift.template → Config.secret.swift and fill in your values.
// Config.secret.swift is gitignored and never committed.

enum Config {
    // AeroDataBox via RapidAPI
    static let rapidAPIKey      = Secrets.rapidAPIKey
    static let rapidAPIHost     = "aerodatabox.p.rapidapi.com"
    static let flightAPIBaseURL = "https://aerodatabox.p.rapidapi.com/flights/number"

    // FlightAware AeroAPI — optional live delay/status overlay
    static let aeroAPIKey     = Secrets.aeroAPIKey
    static let aeroAPIBaseURL = "https://aeroapi.flightaware.com/aeroapi"

    // Timers
    static let displayTimerInterval:  TimeInterval = 30.0   // menu bar label (minute resolution is fine)
    static let pollingTimerInterval:  TimeInterval = 1200.0 // 20 min
    static let positionTimerInterval: TimeInterval = 120.0  // 2 min (OpenSky budget)

    // UserDefaults — flight
    static let lastFlightNumberKey = "lastFlightNumber"

    // UserDefaults — settings (user-configurable)
    static let homeAddressKey         = "settings.homeAddress"
    static let leaveByLeadMinutesKey  = "settings.leaveByLeadMinutes"
    static let defaultLeaveByLeadMin  = 15   // minutes before leave-by time to notify

    // Fly-by alert (UserDefaults — settings)
    static let flyByEnabledKey      = "settings.flyByEnabled"
    static let flyBySoundEnabledKey = "settings.flyBySoundEnabled"
    static let flyBySizeKey         = "settings.flyBySize"
    static let flyBySpeedKey        = "settings.flyBySpeed"
    static let flyByBannerTextKey   = "settings.flyByBannerText"

    static let defaultFlyBySize:  Double = 1.0   // 0.5x – 2.0x
    static let defaultFlyBySpeed: Double = 9.0   // seconds to cross the screen (4 – 16)
    static let defaultFlyByBannerText = "Time to pick up 太太🐷 !!"

    // Bark push notifications
    static let barkDeviceToken = Secrets.barkDeviceToken

    // Tesla Fleet API
    static let teslaClientID        = Secrets.teslaClientID
    static let teslaClientSecret    = Secrets.teslaClientSecret
    static let teslaRedirectURI     = "flightmenubar://auth/callback"
    static let teslaFleetBaseURL    = "https://fleet-api.prd.na.vn.cloud.tesla.com"
    static let teslaKeyServerDomain = Secrets.teslaKeyServerDomain

    // Tesla UserDefaults keys
    // Legacy: OAuth tokens moved to the Keychain (TeslaTokenStore); these keys are read once to migrate.
    static let teslaAccessTokenKey       = "tesla.accessToken"
    static let teslaRefreshTokenKey      = "tesla.refreshToken"
    static let teslaTokenExpiryKey       = "tesla.tokenExpiry"
    static let teslaVehicleIDKey         = "tesla.vehicleID"
    static let teslaVehicleVINKey        = "tesla.vehicleVIN"
    static let teslaVirtualKeyAddedKey   = "tesla.virtualKeyAdded"
    static let teslaPartnerRegisteredKey = "tesla.partnerRegistered"

    // Helpers
    static var homeAddress: String {
        UserDefaults.standard.string(forKey: homeAddressKey)?.trimmingCharacters(in: .whitespaces).isEmpty == false
            ? UserDefaults.standard.string(forKey: homeAddressKey)!
            : Secrets.homeAddress
    }

    static var leaveByLeadMinutes: Int {
        let v = UserDefaults.standard.integer(forKey: leaveByLeadMinutesKey)
        return v > 0 ? v : defaultLeaveByLeadMin
    }

    // Bools default to true (feature is opt-out); UserDefaults has no entry
    // until the user touches the toggle, so absence must read as "on".
    static var flyByEnabled: Bool {
        UserDefaults.standard.object(forKey: flyByEnabledKey) == nil
            ? true
            : UserDefaults.standard.bool(forKey: flyByEnabledKey)
    }

    static var flyBySoundEnabled: Bool {
        UserDefaults.standard.object(forKey: flyBySoundEnabledKey) == nil
            ? true
            : UserDefaults.standard.bool(forKey: flyBySoundEnabledKey)
    }

    static var flyBySize: Double {
        let v = UserDefaults.standard.double(forKey: flyBySizeKey)
        return v > 0 ? v : defaultFlyBySize
    }

    static var flyBySpeed: Double {
        let v = UserDefaults.standard.double(forKey: flyBySpeedKey)
        return v > 0 ? v : defaultFlyBySpeed
    }

    static var flyByBannerText: String {
        let v = UserDefaults.standard.string(forKey: flyByBannerTextKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (v?.isEmpty == false) ? v! : defaultFlyByBannerText
    }
}
