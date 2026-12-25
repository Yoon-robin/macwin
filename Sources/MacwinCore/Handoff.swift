import Foundation
import HighballKit
import os

/// 몇 시간씩 도는 프로그램을 띄우고, 떴다는 증거가 보이면 돌아온다.
enum Handoff {
    /// - Parameters:
    ///   - isUp: 떴는지 알려 준다. 참이 되면 기다림이 끝나고 프로그램은 계속 돈다.
    ///   - isAlive: 띄운 프로세스는 끝났어도 그 프로그램이 다시 켜져 돌고 있는지. 그동안은 `grace`를 세지 않는다.
    ///   - timeout: 이 시간 안에 뜨지 않으면 실패다. `nil`이면 프로그램이 살아 있는 동안 기다린다.
    ///   - grace: 띄운 프로세스가 먼저 끝난 뒤 더 기다리는 시간. 스팀은 자기를 새로 띄우고 끝나거나, 켜져 있는 스팀에 부탁만 하고 끝난다.
    static func launch(_ body: @escaping @Sendable () async throws -> LaunchResult,
                       until isUp: @Sendable () async -> Bool,
                       isAlive: @Sendable () -> Bool = { false },
                       timeout: Duration?, grace: Duration, crashGrace: Duration = .seconds(20),
                       interval: Duration = .seconds(2)) async throws {
        let outcome = OSAllocatedUnfairLock<Result<LaunchResult, any Error>?>(initialState: nil)
        Task.detached {
            let result: Result<LaunchResult, any Error>
            do { result = .success(try await body()) } catch { result = .failure(error) }
            outcome.withLock { $0 = result }
        }
        let clock = ContinuousClock()
        let start = clock.now
        var ended: (at: ContinuousClock.Instant, result: LaunchResult)?
        while true {
            try Task.checkCancellation()
            if await isUp() { return }
            if ended == nil, let result = outcome.withLock({ $0 }) { ended = try (clock.now, result.get()) }
            if ended != nil, isAlive() { ended?.at = clock.now }
            if let ended, clock.now - ended.at >= (ended.result.crashedEarly ? crashGrace : grace) {
                throw GameHostError.ended(log: ended.result.log)
            }
            if let timeout, clock.now - start >= timeout { throw GameHostError.timedOut }
            try await Task.sleep(for: interval)
        }
    }
}
