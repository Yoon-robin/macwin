import AppKit
import MacwinCore
import Observation

/// 화면이 보는 상태와 사용자가 누를 수 있는 동작.
@MainActor @Observable
final class AppModel {
    enum Activity: Equatable {
        case settingUp(SetupProgress)
        case openingSteam(SteamProgress?)
        case requestingGame
        case startingGame
        case stopping

        /// 사용자가 도중에 멈출 수 있는 일.
        var canStop: Bool {
            switch self {
            case .settingUp, .openingSteam, .startingGame: true
            case .requestingGame, .stopping: false
            }
        }
    }

    private(set) var snapshot = Snapshot()
    /// 첫 확인이 끝났는지. 그 전에는 "설치" 단추를 보이지 않는다.
    private(set) var hasLooked = false
    private(set) var isMacSteamRunning = false
    private(set) var activity: Activity?
    private(set) var failure: Failure?

    let host: GameHost
    @ObservationIgnored private var work: Task<Void, Never>?
    @ObservationIgnored private var hasRestartedFirstStart = false
    @ObservationIgnored private var shownQuestion: SteamQuestion?
    @ObservationIgnored private var shownWindows: Set<CGWindowID> = []
    @ObservationIgnored private var awake: (any NSObjectProtocol)?

    init(host: GameHost) { self.host = host }

    var stage: Stage { Stage(snapshot) }

    /// CS2를 받을 자리가 모자란다. 이미 받기 시작했으면 스팀이 스스로 알려 준다.
    var isShortOfSpace: Bool {
        guard stage == .install || stage == .signIn || stage == .getGame, let free = snapshot.freeBytes else { return false }
        return free < CounterStrike.requiredBytes
    }

    // MARK: 동작

    func setUp(reinstallingEngine: Bool = false) {
        run(.settingUp(.engine(nil))) { [host] in
            if reinstallingEngine, host.isRunning() { try await host.stopAll() }
            try await host.setUp(reinstallingEngine: reinstallingEngine) { progress in
                Task { @MainActor in self.advance(to: .settingUp(progress)) }
            }
            self.activity = .openingSteam(nil)
            try await self.openSteamReporting()
        }
    }

    func openSteam() {
        run(.openingSteam(nil)) {
            try await self.openSteamReporting()
            await self.steamWindows().first?.bringForward()
        }
    }

    func restartSteam() {
        run(.openingSteam(nil)) { [host] in
            try await host.stopAll()
            try await self.openSteamReporting()
        }
    }

    func requestGame() { run(.requestingGame) { [host] in try await host.requestGame() } }

    func play() { run(.startingGame) { [host] in try await host.play() } }

    /// 하던 일을 그만두고 스팀과 CS2를 모두 끈다.
    func stopAll() {
        let previous = work
        previous?.cancel()
        activity = .stopping
        failure = nil
        work = Task {
            do {
                if snapshot.isInstalled || host.isRunning() { try await host.stopAll() }
                await previous?.value
            } catch { failure = Failure(error) }
            await look()
            activity = nil
        }
    }

    func quitMacSteam() { macSteam.forEach { $0.terminate() } }

    func dismissFailure() { failure = nil }

    func solve(_ failure: Failure) {
        self.failure = nil
        switch failure.remedy {
        case .reinstallEngine: setUp(reinstallingEngine: true)
        case .restartSteam: restartSteam()
        case .retry:
            switch stage {
            case .install: setUp()
            case .getGame: requestGame()
            case .ready: play()
            case .signIn, .downloading, .playing: openSteam()
            }
        }
    }

    func openLogs() {
        try? FileManager.default.createDirectory(at: host.logs, withIntermediateDirectories: true)
        NSWorkspace.shared.open(host.logs)
    }

    private func openSteamReporting() async throws {
        try await host.openSteam { progress in
            Task { @MainActor in self.advance(to: .openingSteam(progress)) }
        }
    }

    /// 늦게 도착한 진행 보고가 이미 끝났거나 다음 단계로 넘어간 화면을 되돌리지 않게 한다.
    private func advance(to next: Activity) {
        switch (activity, next) {
        case (.settingUp, .settingUp), (.openingSteam, .openingSteam): activity = next
        default: break
        }
    }

    private func run(_ activity: Activity, _ body: @escaping @MainActor () async throws -> Void) {
        guard self.activity == nil else { return }
        self.activity = activity
        failure = nil
        work = Task {
            do { try await body() } catch {
                // 사용자가 멈춘 것은 실패가 아니다. 멈춤을 부른 쪽이 화면을 정리한다.
                if Task.isCancelled { return }
                failure = Failure(error)
            }
            guard !Task.isCancelled else { return }
            await look()
            self.activity = nil
        }
    }

    // MARK: 지켜보기

    /// 앱이 켜져 있는 동안 상태를 읽는다. 게임 중에는 덜 자주 본다.
    func watch() async {
        while !Task.isCancelled {
            await look()
            react()
            await showNewWindow()
            try? await Task.sleep(for: .seconds(stage == .playing ? 10 : 3))
        }
    }

    private func look() async {
        let host = host
        snapshot = await Task.detached(priority: .utility) { host.snapshot() }.value
        isMacSteamRunning = !macSteam.isEmpty
        hasLooked = true
        keepAwakeWhileBusy()
    }

    private func react() {
        if snapshot.isFirstStartStuck, !hasRestartedFirstStart, activity == nil {
            hasRestartedFirstStart = true
            restartSteam()
        }
        // 조용히 켠 스팀의 질문 창은 보이지 않는다. 답을 못 받으면 게임이 영영 안 켜지므로 창을 앞으로 부른다.
        if activity == .startingGame, let question = snapshot.question, question != shownQuestion {
            shownQuestion = question
            Task { do { try await host.openSteam() } catch { failure = Failure(error) } }
        }
    }

    /// 로그인 창이나 게임이 이 앱 뒤에서 뜨면 앞으로 부른다. 창마다 한 번만 해서, 사용자가 이 앱으로 돌아왔을 때 다시 빼앗지 않는다.
    private func showNewWindow() async {
        guard snapshot.isSteamRunning else { return shownWindows = [] }
        let windows = await steamWindows()
        if let front = NSWorkspace.shared.frontmostApplication, windows.contains(where: { $0.owner == front.processIdentifier }) {
            shownWindows.formUnion(windows.map(\.id))
        } else if NSApp.isActive, let new = windows.first(where: { !shownWindows.contains($0.id) }) {
            shownWindows.formUnion(windows.map(\.id))
            new.bringForward()
        }
    }

    private func steamWindows() async -> [ProgramWindow] {
        let host = host
        return ProgramWindow.onScreen(of: await Task.detached(priority: .utility) { host.processes() }.value)
    }

    private func keepAwakeWhileBusy() {
        var isBusy = activity != nil
        if case .downloading = stage, snapshot.isSteamRunning { isBusy = true }
        if isBusy, awake == nil {
            awake = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .idleSystemSleepDisabled], reason: "CS2 설치")
        } else if !isBusy, let token = awake {
            ProcessInfo.processInfo.endActivity(token)
            awake = nil
        }
    }

    private var macSteam: [NSRunningApplication] {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.valvesoftware.steam")
    }
}
