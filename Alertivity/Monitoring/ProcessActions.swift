import AppKit
import Foundation
import Darwin
import OSLog

enum ProcessActions {
    // Test hooks
    static var activityMonitorURLProvider: () -> URL? = {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.ActivityMonitor")
    }
    static var isActivityMonitorRunning: () -> Bool = {
        !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.ActivityMonitor").isEmpty
    }
    static var openApplication: (URL, NSWorkspace.OpenConfiguration) -> Void = { url, configuration in
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            if let error {
                AppLogger.lifecycle.error("Opening Activity Monitor failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
    static var appleScriptRunner: (_ source: String) -> Void = { source in
        DispatchQueue.global(qos: .userInitiated).async {
            guard let script = NSAppleScript(source: source) else { return }
            var errorInfo: NSDictionary?
            script.executeAndReturnError(&errorInfo)
            if let errorInfo {
                let message = errorInfo[NSAppleScript.errorMessage] as? String ?? "Unknown AppleScript error"
                AppLogger.lifecycle.warning("Activity Monitor AppleScript failed: \(message, privacy: .public)")
            }
        }
    }
    static var killHandler: (_ pid: pid_t, _ signal: Int32) -> Int32 = { pid, signal in
        kill(pid, signal)
    }

    /// The standalone build requests the metric tab only on launch. An existing window keeps its tab.
    /// Returns false if Activity Monitor cannot be located.
    @discardableResult
    static func openActivityMonitor(for metric: MetricMenuSelection? = nil) -> Bool {
        guard let url = activityMonitorURLProvider() else {
            AppLogger.lifecycle.error("Activity Monitor application could not be located")
            return false
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
#if !APP_STORE
        if let metric, !isActivityMonitorRunning() {
            configuration.arguments = ["-SelectedTab", "\(metric.activityMonitorTabIndex)"]
        }
#endif
        AppLogger.lifecycle.info("Opening Activity Monitor; metric: \(metric?.rawValue ?? "default", privacy: .public)")
        openApplication(url, configuration)
        return true
    }

    static func revealInActivityMonitor(_ process: ProcessUsage) {
        _ = openActivityMonitor()

        let searchTerm = process.searchTerm.appleScriptEscaped
        let script = """
        delay 0.3
        tell application "System Events"
            if not (exists process "Activity Monitor") then
                return
            end if
            tell process "Activity Monitor"
                set frontmost to true
                delay 0.1
                key code 18 using {command down}
                delay 0.2
                keystroke "f" using {command down}
                delay 0.2
                keystroke "\(searchTerm)"
            end tell
        end tell
        """

        appleScriptRunner(script)
    }

    static func terminate(_ process: ProcessUsage) {
        let pid = process.pid
        guard pid > 0 else { return }
        let terminateResult = killHandler(pid, SIGTERM)
        if terminateResult != 0 {
            _ = killHandler(pid, SIGKILL)
        }
    }
}

extension MetricMenuSelection {
    /// Activity Monitor’s launch preference reserves index 2 for Energy.
    var activityMonitorTabIndex: Int {
        switch self {
        case .cpu: 0
        case .memory: 1
        case .disk: 3
        case .network: 4
        }
    }
}

extension String {
    var appleScriptEscaped: String {
        var result = ""
        for character in self {
            switch character {
            case "\\":
                result.append("\\\\") // Escape backslash once for AppleScript string literal
            case "\"":
                result.append("\\\\\"")
            default:
                result.append(character)
            }
        }
        return result
    }
}
