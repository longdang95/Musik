import os

enum DiagnosticsLogger {
    static let auth = Logger(subsystem: "com.longdang95.Musik", category: "Auth")
    static let api = Logger(subsystem: "com.longdang95.Musik", category: "API")
    static let webKit = Logger(subsystem: "com.longdang95.Musik", category: "WebKit")
    static let player = Logger(subsystem: "com.longdang95.Musik", category: "Player")
    static let ui = Logger(subsystem: "com.longdang95.Musik", category: "UI")
    static let notification = Logger(subsystem: "com.longdang95.Musik", category: "Notification")
    static let ai = Logger(subsystem: "com.longdang95.Musik", category: "AI")
    static let app = Logger(subsystem: "com.longdang95.Musik", category: "App")
    static let scripting = Logger(subsystem: "com.longdang95.Musik", category: "Scripting")
    static let appIntents = Logger(subsystem: "com.longdang95.Musik", category: "AppIntents")
    static let airplay = Logger(subsystem: "com.longdang95.Musik", category: "AirPlay")
    static let scrobbling = Logger(subsystem: "com.longdang95.Musik", category: "Scrobbling")
    static let extensions = Logger(subsystem: "com.longdang95.Musik", category: "Extensions")
    static let history = Logger(subsystem: "com.longdang95.Musik", category: "History")
    static let equalizer = Logger(subsystem: "com.longdang95.Musik", category: "Equalizer")
}
