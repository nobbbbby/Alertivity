import Testing
import AppKit
@testable import Alertivity

@Suite(.serialized) struct ProcessActionsTests {
    @Test
    func openActivityMonitorOpensAppWithoutAppleScript() {
        var openedURL: URL?
        var openedConfiguration: NSWorkspace.OpenConfiguration?
        var ranScript = false

        let dummyURL = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        let originalURLProvider = ProcessActions.activityMonitorURLProvider
        let originalOpenApplication = ProcessActions.openApplication
        let originalScriptRunner = ProcessActions.appleScriptRunner
        defer {
            ProcessActions.activityMonitorURLProvider = originalURLProvider
            ProcessActions.openApplication = originalOpenApplication
            ProcessActions.appleScriptRunner = originalScriptRunner
        }

        ProcessActions.activityMonitorURLProvider = { dummyURL }
        ProcessActions.openApplication = { url, config in
            openedURL = url
            openedConfiguration = config
        }
        ProcessActions.appleScriptRunner = { _ in
            ranScript = true
        }

        let didOpen = ProcessActions.openActivityMonitor()

        expectTrue(didOpen)
        expectEqual(openedURL, dummyURL)
        expectTrue(openedConfiguration?.activates ?? false)
        expectEqual(openedConfiguration?.arguments ?? [], [])
        expectFalse(ranScript)
    }

    @Test(arguments: [
        (MetricMenuSelection.cpu, 0),
        (MetricMenuSelection.memory, 1),
        (MetricMenuSelection.disk, 3),
        (MetricMenuSelection.network, 4)
    ])
    func openActivityMonitorForMetricUsesSelectedTabOnColdLaunchWithoutAccessibility(
        metric: MetricMenuSelection,
        expectedTabIndex: Int
    ) {
        var openedURL: URL?
        var openedConfiguration: NSWorkspace.OpenConfiguration?
        var ranScript = false

        let dummyURL = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        let originalURLProvider = ProcessActions.activityMonitorURLProvider
        let originalRunningCheck = ProcessActions.isActivityMonitorRunning
        let originalOpenApplication = ProcessActions.openApplication
        let originalScriptRunner = ProcessActions.appleScriptRunner
        defer {
            ProcessActions.activityMonitorURLProvider = originalURLProvider
            ProcessActions.isActivityMonitorRunning = originalRunningCheck
            ProcessActions.openApplication = originalOpenApplication
            ProcessActions.appleScriptRunner = originalScriptRunner
        }

        ProcessActions.activityMonitorURLProvider = { dummyURL }
        ProcessActions.isActivityMonitorRunning = { false }
        ProcessActions.openApplication = { url, config in
            openedURL = url
            openedConfiguration = config
        }
        ProcessActions.appleScriptRunner = { _ in ranScript = true }

        let didOpen = ProcessActions.openActivityMonitor(for: metric)

        expectTrue(didOpen)
        expectEqual(openedURL, dummyURL)
        expectTrue(openedConfiguration?.activates ?? false)
        expectEqual(openedConfiguration?.arguments ?? [], ["-SelectedTab", "\(expectedTabIndex)"])
        #expect(!ranScript)
    }

    @Test(arguments: MetricMenuSelection.allCases)
    func alreadyRunningActivityMonitorActivatesWithoutTabChange(metric: MetricMenuSelection) {
        var openedConfiguration: NSWorkspace.OpenConfiguration?
        var ranScript = false

        let dummyURL = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        let originalURLProvider = ProcessActions.activityMonitorURLProvider
        let originalRunningCheck = ProcessActions.isActivityMonitorRunning
        let originalOpenApplication = ProcessActions.openApplication
        let originalScriptRunner = ProcessActions.appleScriptRunner
        defer {
            ProcessActions.activityMonitorURLProvider = originalURLProvider
            ProcessActions.isActivityMonitorRunning = originalRunningCheck
            ProcessActions.openApplication = originalOpenApplication
            ProcessActions.appleScriptRunner = originalScriptRunner
        }

        ProcessActions.activityMonitorURLProvider = { dummyURL }
        ProcessActions.isActivityMonitorRunning = { true }
        ProcessActions.appleScriptRunner = { _ in ranScript = true }
        ProcessActions.openApplication = { _, config in
            openedConfiguration = config
        }

        let didOpen = ProcessActions.openActivityMonitor(for: metric)

        expectTrue(didOpen)
        #expect(openedConfiguration?.activates == true)
        #expect(openedConfiguration?.arguments.isEmpty == true)
        #expect(!ranScript)
    }

    @Test
    func openActivityMonitorReturnsFalseWhenAppUnavailable() {
        var didInvokeOpen = false

        let originalURLProvider = ProcessActions.activityMonitorURLProvider
        let originalOpenApplication = ProcessActions.openApplication
        defer {
            ProcessActions.activityMonitorURLProvider = originalURLProvider
            ProcessActions.openApplication = originalOpenApplication
        }

        ProcessActions.activityMonitorURLProvider = { nil }
        ProcessActions.openApplication = { _, _ in
            didInvokeOpen = true
        }

        let didOpen = ProcessActions.openActivityMonitor()

        expectFalse(didOpen)
        expectFalse(didInvokeOpen)
    }

    @Test
    func menuStatusViewDefaultMetricActionOpensActivityMonitorForMetric() {
        var openedURL: URL?
        var openedConfiguration: NSWorkspace.OpenConfiguration?

        let dummyURL = URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app")
        let originalURLProvider = ProcessActions.activityMonitorURLProvider
        let originalRunningCheck = ProcessActions.isActivityMonitorRunning
        let originalOpenApplication = ProcessActions.openApplication
        defer {
            ProcessActions.activityMonitorURLProvider = originalURLProvider
            ProcessActions.isActivityMonitorRunning = originalRunningCheck
            ProcessActions.openApplication = originalOpenApplication
        }

        ProcessActions.activityMonitorURLProvider = { dummyURL }
        ProcessActions.isActivityMonitorRunning = { false }
        ProcessActions.openApplication = { url, config in
            openedURL = url
            openedConfiguration = config
        }

        let view = MenuStatusView(metrics: .previewNormal)
        view.onOpenActivityMonitor(.memory)

        expectEqual(openedURL, dummyURL)
        expectTrue(openedConfiguration?.activates ?? false)
        expectEqual(openedConfiguration?.arguments ?? [], ["-SelectedTab", "1"])
    }

    @Test
    func revealInActivityMonitorOpensAppAndRunsScript() {
        var openedURL: URL?
        var openedConfiguration: NSWorkspace.OpenConfiguration?
        var scriptSource: String?

        let dummyURL = URL(fileURLWithPath: "/Applications/Activity Monitor.app")
        let originalURLProvider = ProcessActions.activityMonitorURLProvider
        let originalOpenApplication = ProcessActions.openApplication
        let originalScriptRunner = ProcessActions.appleScriptRunner
        defer {
            ProcessActions.activityMonitorURLProvider = originalURLProvider
            ProcessActions.openApplication = originalOpenApplication
            ProcessActions.appleScriptRunner = originalScriptRunner
        }

        ProcessActions.activityMonitorURLProvider = { dummyURL }
        ProcessActions.openApplication = { url, config in
            openedURL = url
            openedConfiguration = config
        }
        ProcessActions.appleScriptRunner = { source in
            scriptSource = source
        }

        let process = ProcessUsage(
            pid: 1234,
            command: "/Applications/Safari.app/Contents/MacOS/Safari",
            cpuPercent: 0.3,
            memoryPercent: 0.1,
            triggers: [.cpu]
        )

        ProcessActions.revealInActivityMonitor(process)

        expectEqual(openedURL, dummyURL)
        expectTrue(openedConfiguration?.activates ?? false)
        expectTrue(scriptSource?.contains(process.displayName) ?? false)
    }

    @Test
    func terminateFallsBackToKillWhenTermFails() {
        var calls: [(pid_t, Int32)] = []
        let originalKill = ProcessActions.killHandler
        defer { ProcessActions.killHandler = originalKill }

        ProcessActions.killHandler = { pid, signal in
            calls.append((pid, signal))
            return calls.count == 1 ? -1 : 0
        }

        let process = ProcessUsage(
            pid: 9999,
            command: "dummy",
            cpuPercent: 0.1,
            memoryPercent: 0.1,
            triggers: [.cpu]
        )

        ProcessActions.terminate(process)

        expectEqual(calls.count, 2)
        expectEqual(calls[0].0, process.pid)
        expectEqual(calls[0].1, SIGTERM)
        expectEqual(calls[1].1, SIGKILL)
    }

}
