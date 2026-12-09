import Foundation

/// How the app was started.
///
/// The distinction matters for what the app is allowed to put on the screen.
/// A launch the user asked for can greet them; a launch macOS made on its
/// own — at login, for example — must stay out of the way.
enum LaunchContext {

    /// The app was started by macOS, without the user asking for it.
    case automatic

    /// The user started the app.
    case user

    /// Whether the app was started without the user asking for it.
    var isAutomatic: Bool { self == .automatic }

    /// Works out how this launch happened.
    ///
    /// launchd gives every process it starts the name of the job it belongs
    /// to. A login item is started by the job named `2.<bundle id>`, while
    /// an app the user opens is started by a job named
    /// `application.<bundle id>…`. The name is the only reliable way to tell
    /// the two apart: the parent process is launchd in both cases.
    static var current: LaunchContext {
        guard let bundleID = Bundle.main.bundleIdentifier else { return .user }
        let job = ProcessInfo.processInfo.environment["XPC_SERVICE_NAME"]
        return job == "2." + bundleID ? .automatic : .user
    }
}
