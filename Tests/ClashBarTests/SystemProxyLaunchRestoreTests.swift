import XCTest
@testable import ClashBar

// MARK: - SystemProxyLaunchRestorePolicyTests

final class SystemProxyLaunchRestorePolicyTests: XCTestCase {
    func testSkipsRestoreWhenSwitchOffAndQuitMemoryAbsent() {
        XCTAssertFalse(SystemProxyLaunchRestorePolicy.shouldPendRestore(
            autoEnableOnLaunch: false,
            quitStateWasEnabled: nil))
    }

    func testSkipsRestoreWhenSwitchOffAndQuitMemoryOff() {
        XCTAssertFalse(SystemProxyLaunchRestorePolicy.shouldPendRestore(
            autoEnableOnLaunch: false,
            quitStateWasEnabled: false))
    }

    func testPendsRestoreFromQuitMemoryOnlyWhenSwitchOff() {
        XCTAssertTrue(SystemProxyLaunchRestorePolicy.shouldPendRestore(
            autoEnableOnLaunch: false,
            quitStateWasEnabled: true))
    }

    func testPendsRestoreWheneverSwitchIsOn() {
        XCTAssertTrue(SystemProxyLaunchRestorePolicy.shouldPendRestore(
            autoEnableOnLaunch: true,
            quitStateWasEnabled: nil))
        XCTAssertTrue(SystemProxyLaunchRestorePolicy.shouldPendRestore(
            autoEnableOnLaunch: true,
            quitStateWasEnabled: false))
        XCTAssertTrue(SystemProxyLaunchRestorePolicy.shouldPendRestore(
            autoEnableOnLaunch: true,
            quitStateWasEnabled: true))
    }
}

// MARK: - SystemProxyLaunchRestoreMachineTests

final class SystemProxyLaunchRestoreMachineTests: XCTestCase {
    func testEvaluateAtLaunchDoesNothingWithoutAnySource() {
        var machine = SystemProxyLaunchRestoreMachine()
        let actions = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: false, quitStateWasEnabled: false))
        XCTAssertEqual(actions, [])
        XCTAssertNil(machine.pendingSource)
    }

    func testEvaluateAtLaunchPendsQuitMemoryOnlyWithoutArmedLog() {
        var machine = SystemProxyLaunchRestoreMachine()
        let actions = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: false, quitStateWasEnabled: true))
        XCTAssertEqual(actions, [.pendRestore(source: .quitMemory)])
        XCTAssertEqual(machine.pendingSource, .quitMemory)
    }

    func testEvaluateAtLaunchPendsLaunchAutoEnableWithArmedLog() {
        var machine = SystemProxyLaunchRestoreMachine()
        let actions = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: true, quitStateWasEnabled: false))
        XCTAssertEqual(actions, [.pendRestore(source: .launchAutoEnable), .logArmed])
        XCTAssertEqual(machine.pendingSource, .launchAutoEnable)
    }

    func testEvaluateAtLaunchPendsBothSourcesWithArmedLog() {
        var machine = SystemProxyLaunchRestoreMachine()
        let actions = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: true, quitStateWasEnabled: true))
        XCTAssertEqual(actions, [.pendRestore(source: .both), .logArmed])
        XCTAssertEqual(machine.pendingSource, .both)
    }

    func testCoreStartFailureLogsSkippedExactlyOnce() {
        var machine = SystemProxyLaunchRestoreMachine()
        _ = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: true, quitStateWasEnabled: false))
        XCTAssertEqual(machine.handle(.coreStartFailed), [.logSkipped])
        XCTAssertEqual(machine.handle(.coreStartFailed), [])
    }

    func testCoreTerminationLogsSkippedExactlyOnce() {
        var machine = SystemProxyLaunchRestoreMachine()
        _ = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: true, quitStateWasEnabled: true))
        XCTAssertEqual(machine.handle(.coreTerminatedUnexpectedly), [.logSkipped])
        XCTAssertEqual(machine.handle(.coreTerminatedUnexpectedly), [])
        XCTAssertEqual(machine.handle(.coreStartFailed), [])
    }

    func testCoreFailureStaysSilentForQuitMemoryOnlySource() {
        var machine = SystemProxyLaunchRestoreMachine()
        _ = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: false, quitStateWasEnabled: true))
        XCTAssertEqual(machine.handle(.coreStartFailed), [])
        XCTAssertEqual(machine.handle(.coreTerminatedUnexpectedly), [])
    }

    func testCoreBootstrapCompletedAppliesRestoreWhenPending() {
        var machine = SystemProxyLaunchRestoreMachine()
        _ = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: false, quitStateWasEnabled: true))
        XCTAssertEqual(machine.handle(.coreBootstrapCompleted), [.applyRestore])
    }

    func testEventsWithoutPendingRestoreDoNothing() {
        var machine = SystemProxyLaunchRestoreMachine()
        XCTAssertEqual(machine.handle(.coreBootstrapCompleted), [])
        XCTAssertEqual(machine.handle(.coreStartFailed), [])
        XCTAssertEqual(machine.handle(.coreTerminatedUnexpectedly), [])
    }

    func testRestoreConsumedClearsPendingAndPreventsFurtherActions() {
        var machine = SystemProxyLaunchRestoreMachine()
        _ = machine.handle(.evaluateAtLaunch(autoEnableOnLaunch: true, quitStateWasEnabled: true))
        XCTAssertEqual(machine.handle(.restoreConsumed), [])
        XCTAssertNil(machine.pendingSource)
        XCTAssertEqual(machine.handle(.coreBootstrapCompleted), [])
        XCTAssertEqual(machine.handle(.coreTerminatedUnexpectedly), [])
    }
}
