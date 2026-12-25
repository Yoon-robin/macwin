@testable import HighballKit
import XCTest
@testable import MacwinCore

final class HandoffTests: XCTestCase {
    private let log = URL(fileURLWithPath: "/tmp/steam.log")
    private let tick = Duration.milliseconds(5)

    func testReturnsWhileTheProgramKeepsRunning() async throws {
        try await Handoff.launch({ try await Task.sleep(for: .seconds(60)); return self.result(status: 0) },
                                 until: { true }, timeout: .seconds(1), grace: .zero, interval: tick)
    }

    func testPassesOnTheLaunchError() async {
        await assertThrows({ throw URLError(.notConnectedToInternet) }) { $0 is URLError }
    }

    func testAnEarlyCrashIsReported() async {
        await assertThrows({ self.result(status: 3) }, grace: .seconds(60)) { error in
            if case GameHostError.ended(let log) = error { return log == self.log }
            return false
        }
    }

    /// 스팀은 자기를 새로 띄우고 먼저 끝난다. 그 틈을 실패로 보면 안 된다.
    func testACleanExitGetsItsGrace() async throws {
        let start = ContinuousClock.now
        try await Handoff.launch({ self.result(status: 0) }, until: { ContinuousClock.now - start > .milliseconds(80) },
                                 timeout: nil, grace: .seconds(5), interval: tick)
    }

    /// 첫 실행 때 스팀은 두 번 업데이트하며 다시 켜진다. 그게 유예보다 길어도 스팀이 살아 있으면 실패가 아니다.
    func testARelaunchedProgramOutlivesTheGrace() async throws {
        let start = ContinuousClock.now
        try await Handoff.launch({ self.result(status: 0) }, until: { ContinuousClock.now - start > .milliseconds(200) },
                                 isAlive: { true }, timeout: nil, grace: .milliseconds(20), interval: tick)
    }

    func testTheGraceStartsWhenTheRelaunchedProgramEnds() async {
        let start = ContinuousClock.now
        do {
            try await Handoff.launch({ self.result(status: 0) }, until: { false },
                                     isAlive: { ContinuousClock.now - start < .milliseconds(100) }, timeout: nil, grace: .milliseconds(20), interval: tick)
            XCTFail("실패했어야 한다")
        } catch {
            guard case GameHostError.ended = error else { return XCTFail("\(error)") }
            // 유예는 마지막으로 살아 있는 것을 본 때부터 센다. 살아 있던 100ms 안에는 실패하면 안 된다.
            XCTAssertGreaterThanOrEqual(ContinuousClock.now - start, .milliseconds(100))
        }
    }

    func testGivesUpAfterTheTimeout() async {
        await assertThrows({ try await Task.sleep(for: .seconds(60)); return self.result(status: 0) }, timeout: .milliseconds(30)) { error in
            if case GameHostError.timedOut = error { return true }
            return false
        }
    }

    func testStoppingEndsTheWait() async {
        let waiting = Task { [tick] in
            try await Handoff.launch({ try await Task.sleep(for: .seconds(60)); return self.result(status: 0) },
                                     until: { false }, timeout: nil, grace: .zero, interval: tick)
        }
        waiting.cancel()
        let outcome = await waiting.result
        XCTAssertThrowsError(try outcome.get()) { XCTAssertTrue($0 is CancellationError) }
    }

    private func result(status: Int32) -> LaunchResult { LaunchResult(exitStatus: status, duration: 1, log: log) }

    private func assertThrows(_ body: @escaping @Sendable () async throws -> LaunchResult, timeout: Duration? = nil, grace: Duration = .zero,
                              _ matches: (any Error) -> Bool, line: UInt = #line) async {
        do {
            try await Handoff.launch(body, until: { false }, timeout: timeout, grace: grace, crashGrace: .milliseconds(20), interval: tick)
            XCTFail("실패했어야 한다", line: line)
        } catch { XCTAssertTrue(matches(error), "\(error)", line: line) }
    }
}
