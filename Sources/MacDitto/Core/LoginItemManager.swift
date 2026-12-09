import Foundation
import AppKit
import ServiceManagement

/// Manages the "Start at login" option.
///
/// The option is backed by `SMAppService.mainApp`, the modern replacement for
/// the `SMLoginItemSetEnabled` trick. macOS records the app in its login items
/// database, so the entry is visible — and can be turned off — in *System
/// Settings › General › Login Items*.
///
/// The status macOS reports is the single source of truth. The `RunOnStartUp`
/// preference only records what the user asked for; the real state is always
/// read back from the system, because the record is dropped whenever the app
/// bundle is replaced (a rebuild, a reinstall) and because the user may change
/// the setting in System Settings without touching the app.
final class LoginItemManager: ObservableObject {

    static let shared = LoginItemManager()

    /// The status macOS reports for the login item.
    @Published private(set) var status: SMAppService.Status = .notRegistered

    /// The reason the last attempt to change the option failed, if any.
    @Published private(set) var lastError: LoginItemFailure?

    /// Whether macOS will start the app at login.
    var isEnabled: Bool { status == .enabled }

    /// Whether the app is in the login items list but the user still has to
    /// allow it in System Settings.
    var needsApproval: Bool { status == .requiresApproval }

    /// Whether the app is in the login items list at all, approved or not.
    var isRegistered: Bool { status == .enabled || status == .requiresApproval }

    private init() {
        status = SMAppService.mainApp.status
    }

    /// Reads the current status from macOS.
    @MainActor
    func refresh() {
        status = SMAppService.mainApp.status
    }

    /// Turns the login item on or off.
    ///
    /// Returns `true` when macOS accepted the change. When it did not, the
    /// reason is left in `lastError` so the caller can explain it.
    @MainActor
    @discardableResult
    func setEnabled(_ enabled: Bool) -> Bool {
        lastError = nil

        // Turning the item off when it is not there is not a failure — the
        // desired state has been reached either way.
        if !enabled {
            guard isRegistered else {
                refresh()
                return true
            }
        }

        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            refresh()
            // A login item the user has blocked in System Settings is
            // reported as needing approval, and macOS then refuses to touch
            // it — that is the user's decision, not a broken installation.
            lastError = LoginItemFailure(error: error,
                                         blockedByUser: status == .requiresApproval)
            return false
        }

        refresh()

        // `register()` can succeed without producing a usable record — for
        // instance when the bundle is not one macOS accepts as a login item.
        // The status is the only trustworthy answer, so it is checked here
        // rather than the absence of an error.
        if enabled != isRegistered {
            lastError = LoginItemFailure(reason: .notAccepted)
            return false
        }

        return true
    }

    /// Opens *System Settings › General › Login Items*.
    @MainActor
    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    /// Shows the last failure to the user, with a shortcut to System Settings.
    @MainActor
    func presentFailure() {
        guard let failure = lastError else { return }

        let alert = NSAlert()
        alert.messageText = L("alert.loginItem.title")
        alert.informativeText = failure.message
        alert.addButton(withTitle: L("alert.loginItem.openSettings"))
        alert.addButton(withTitle: L("alert.loginItem.later"))

        if alert.runModal() == .alertFirstButtonReturn {
            openSystemSettings()
        }
    }
}

extension SMAppService.Status {
    /// A readable name for the status, used in the logs and the status file.
    var displayName: String {
        switch self {
        case .notRegistered: return "not-registered"
        case .enabled: return "enabled"
        case .requiresApproval: return "requires-approval"
        case .notFound: return "not-found"
        @unknown default: return "unknown"
        }
    }
}

/// Why the login item could not be changed.
struct LoginItemFailure {
    /// The kind of problem.
    enum Reason {
        /// macOS refused the operation.
        case notPermitted
        /// The user turned the login item off in System Settings.
        case deniedByUser
        /// The app is not signed, so macOS will not register it.
        case invalidSignature
        /// There was nothing to unregister.
        case notFound
        /// macOS accepted the call but the login item is still not there.
        case notAccepted
        /// Anything else.
        case unknown
    }

    let reason: Reason

    /// What the system said, kept for the cases that are not recognised.
    let detail: String?

    /// The message shown to the user, in the current language.
    var message: String {
        let text: String
        switch reason {
        case .notPermitted:
            text = L("alert.loginItem.notPermitted")
        case .deniedByUser:
            text = L("alert.loginItem.deniedByUser")
        case .invalidSignature:
            text = L("alert.loginItem.invalidSignature")
        case .notFound:
            text = L("alert.loginItem.notFound")
        case .notAccepted:
            text = L("alert.loginItem.notAccepted")
        case .unknown:
            text = L("alert.loginItem.unknown")
        }

        guard let detail, !detail.isEmpty else { return text }
        return text + "\n\n" + detail
    }

    init(reason: Reason, detail: String? = nil) {
        self.reason = reason
        self.detail = detail
    }

    /// Works out what went wrong from the error `SMAppService` threw.
    ///
    /// ServiceManagement reports its failures as `NSError`s in a domain of its
    /// own. The numeric codes are not part of the public API, so the one that
    /// is known is matched by hand, the states the app can see for itself are
    /// matched directly, and everything else keeps the system's own wording.
    init(error: Error, blockedByUser: Bool = false) {
        let nsError = error as NSError

        let detail = (nsError.userInfo[NSLocalizedFailureReasonErrorKey] as? String)
            ?? nsError.localizedDescription

        var reason: Reason
        if blockedByUser {
            reason = .deniedByUser
        } else if nsError.domain == LoginItemFailure.serviceManagementDomain {
            // 1 is "operation not permitted", which is what macOS returns
            // when the bundle is not in a place it accepts as a login item.
            switch nsError.code {
            case 1: reason = .notPermitted
            default: reason = .unknown
            }
        } else {
            reason = .unknown
        }

        // A few failures only describe themselves in the system's wording.
        let wording = detail.lowercased()
        if wording.contains("signature") {
            reason = .invalidSignature
        } else if wording.contains("not found") || wording.contains("no such") {
            reason = .notFound
        }

        self.reason = reason
        self.detail = detail
    }

    /// The domain ServiceManagement uses for the errors of `SMAppService`.
    private static let serviceManagementDomain: String = {
        if #available(macOS 15.0, *) {
            return SMAppServiceErrorDomain
        }
        return "SMAppServiceErrorDomain"
    }()
}
