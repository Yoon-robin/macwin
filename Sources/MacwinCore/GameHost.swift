import Foundation
import HighballKit
import os

/// CS2를 돌리는 윈도우 환경 하나를 만들고, 켜고, 끈다. 화면은 모른다.
///
/// 게임은 늘 스팀을 거쳐 켠다. `cs2.exe`를 바로 켜면 VAC가 보안 서버 접속을 막는다.
/// 게임 파일과 VAC는 건드리지 않는다.
public struct GameHost: Sendable {
    static let environmentName = "CS2"

    private let paths: HighballPaths
    private let engineManifest: URL
    private let steamRecipe: URL

    /// - Parameter resources: `engine-manifest.json`과 `steam.json`이 든 폴더.
    public init(resources: URL, home: URL? = nil) {
        paths = HighballPaths(home: home)
        engineManifest = resources.appending(path: "engine-manifest.json")
        steamRecipe = resources.appending(path: "steam.json")
    }

    public var logs: URL { paths.logs }

    // MARK: 상태

    public func snapshot() -> Snapshot {
        var now = Snapshot()
        now.freeBytes = freeBytes()
        guard let bottle = try? BottleStore(paths: paths).get(Self.environmentName),
              let engine = try? EngineStore(paths: paths).engine(bottle.settings.engineID), engine.isComplete,
              isSteamInstalled(in: bottle) else { return now }
        let steam = steamFolder(in: bottle)
        now.isInstalled = true
        now.isSteamRunning = WineRunner.steamIsRunning(inPrefix: bottle.url)
        now.hasSignedIn = !SteamAccounts.known(steamRoot: steam).isEmpty
        now.game = CounterStrike.files(in: SteamLibrary.steamappsDirectories(of: bottle))
        if now.isSteamRunning {
            now.isFirstStartStuck = SteamFirstStart.isHung(steamRoot: steam)
            now.isPlaying = isPlaying()
            if !now.isPlaying, let pending = SteamGameAction.pending(steamRoot: steam), pending.appID == CounterStrike.appID {
                now.question = SteamQuestion(attempt: pending.actionID)
            }
        }
        return now
    }

    private func isPlaying() -> Bool {
        SessionWatch.isAlive(markers: SessionWatch.markers(installdir: CounterStrike.folder), ps: SessionWatch.currentProcessList())
    }

    private func freeBytes() -> Int64? {
        // 처음에는 폴더가 아직 없으므로 있는 상위 폴더에 묻는다.
        var folder = paths.home
        while !FileManager.default.fileExists(atPath: folder.path), folder.path != "/" { folder.deleteLastPathComponent() }
        return try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]).volumeAvailableCapacityForImportantUsage
    }

    // MARK: 설치

    /// 없는 것만 설치한다. 도중에 멈췄다가 다시 불러도 된다.
    public func setUp(reinstallingEngine: Bool = false, report: @escaping @Sendable (SetupProgress) -> Void) async throws {
        let manifest = try EngineManifest.load(from: engineManifest)
        if manifest.requiresRosetta, try !Rosetta.isWorking() {
            report(.rosetta)
            try await Rosetta.install()
        }
        let bottles = BottleStore(paths: paths)
        let existing = try? bottles.get(Self.environmentName)
        let engine = try await self.engine(for: existing, manifest: manifest, reinstalling: reinstallingEngine, report: report)
        try Task.checkCancellation()

        report(.windows)
        var bottle: Bottle
        if let existing {
            bottle = existing
            if bottle.settings.engineID != engine.id {
                bottle.settings.engineID = engine.id
                try bottles.update(bottle)
            }
            if BottleStore.needsPreflightRepair(bottle) {
                try await BottleStore.refreshPrefix(runner: WineRunner(paths: paths, engine: engine, bottle: bottle), bottle: bottle)
            }
        } else {
            bottle = try await bottles.create(name: Self.environmentName, engine: engine, renderer: .dxmt)
        }
        try Task.checkCancellation()

        guard !isSteamInstalled(in: bottle) else { return }
        report(.steam)
        var recipe = RecipeRunner(paths: paths, engine: engine, bottle: bottle)
        _ = try await recipe.apply(Recipe.load(from: steamRecipe))
        guard isSteamInstalled(in: bottle) else { throw GameHostError.steamNotInstalled }
    }

    /// 환경이 쓰던 엔진이 온전하면 그대로 쓰고, 아니면 앱에 든 목록대로 설치한다.
    private func engine(for bottle: Bottle?, manifest: EngineManifest, reinstalling: Bool,
                        report: @escaping @Sendable (SetupProgress) -> Void) async throws -> InstalledEngine {
        let store = EngineStore(paths: paths)
        if !reinstalling, let engine = try? store.engine(bottle?.settings.engineID ?? manifest.id), engine.isComplete { return engine }
        report(.engine(nil))
        let total = manifest.components.values.filter { !$0.isOptional }.reduce(Int64(0)) { $0 + Int64($1.size ?? 0) }
        let received = OSAllocatedUnfairLock<[String: Int64]>(initialState: [:])
        return try await store.install(manifest, includeOptional: false) { name, bytes, _ in
            let done = received.withLock { $0[name] = bytes; return $0.values.reduce(0, +) }
            report(.engine(Transfer(done: min(done, total), total: total)))
        }
    }

    // MARK: 스팀

    /// 스팀 창을 연다. 켜져 있으면 창만 앞으로 부르고, 꺼져 있으면 켜질 때까지 기다린다.
    public func openSteam(report: @escaping @Sendable (SteamProgress) -> Void = { _ in }) async throws {
        let (runner, bottle) = try open()
        if runner.steamIsRunning() {
            _ = try await runner.showRunningSteam()
        } else {
            try await startSteam(runner, in: bottle, arguments: [], report: report)
        }
    }

    /// 스팀에 CS2 설치 창을 띄운다. 어느 디스크에 받을지는 그 창에서 고른다.
    public func requestGame() async throws {
        let (runner, bottle) = try open()
        let request = "steam://install/\(CounterStrike.appID)"
        if runner.steamIsRunning() {
            _ = try await runner.forwardToRunningSteam([request])
        } else {
            try await startSteam(runner, in: bottle, arguments: [request], report: { _ in })
        }
    }

    private func startSteam(_ runner: WineRunner, in bottle: Bottle, arguments: [String],
                            report: @escaping @Sendable (SteamProgress) -> Void) async throws {
        await BottleStore.preflight(runner: runner, bottle: bottle)
        // 스팀 창은 msync에서 멈추고 게임은 msync에서 40%쯤 빠르다. 동기화 방식은 wineserver가 켜질 때
        // 정해지므로, 창을 새로 열 때는 서버까지 내리고 동기화를 끈 채 켠다.
        if ProcessTable.liveServer(forPrefix: bottle.url) != nil {
            _ = try runner.kill()
            try await Task.sleep(for: .seconds(2))
        }
        let pin = Pin(name: "Steam", path: Pin.storagePath(for: steamProgram(in: bottle), driveC: bottle.driveC),
                      arguments: arguments, environment: ["WINEMSYNC": "0", "WINEESYNC": "0"], renderer: .dxmt)
        let steam = steamFolder(in: bottle)
        try await Handoff.launch({
            try await runner.startResumingKnownSteamCrash(pin: pin) { line in
                if let progress = SteamProgress(line: line) { report(progress) }
            }.result
        }, until: {
            // 첫 실행이 굳으면 창은 끝내 안 뜬다. 여기서 돌아가야 화면이 그것을 보고 스팀을 다시 켠다.
            hasSteamWindow(in: bottle) || SteamFirstStart.isHung(steamRoot: steam)
        }, isAlive: { runner.steamIsRunning() }, timeout: nil, grace: .seconds(90))
    }

    /// 스팀은 첫 실행 때 두 번 업데이트하며 스스로 다시 켜진다. 창을 그리는 프로세스는 그게 다 끝나야 뜬다.
    private func hasSteamWindow(in bottle: Bottle) -> Bool {
        ProcessTable.processes(ofPrefix: bottle.url).contains { pid in
            ProcessTable.commandLineAndEnvironment(of: pid)?.arguments.first?.lowercased().hasSuffix("steamwebhelper.exe") ?? false
        }
    }

    // MARK: 게임

    /// 스팀을 거쳐 CS2를 켜고, 게임이 뜨면 돌아온다.
    public func play() async throws {
        let (runner, bottle) = try open()
        await BottleStore.preflight(runner: runner, bottle: bottle)
        // 창을 열려고 동기화를 끈 스팀이 돌고 있으면 게임도 느린 쪽을 물려받는다. 그럴 때만 스팀을 다시 켠다.
        _ = try await runner.restartSteamIfMismatched(renderer: .dxmt)
        let steam = steamProgram(in: bottle)
        try await Handoff.launch({
            try await runner.start(steam, arguments: ["-silent", "-applaunch", String(CounterStrike.appID)], renderer: .dxmt)
        }, until: { isPlaying() }, timeout: .seconds(360), grace: .seconds(360))
    }

    /// 스팀과 CS2, 윈도우 환경을 모두 끈다.
    public func stopAll() async throws {
        let (runner, _) = try open()
        _ = try await Task.detached { try runner.kill() }.value
    }

    /// 윈도우 프로그램이 하나라도 도는지.
    public func isRunning() -> Bool { !processes().isEmpty }

    /// 지금 도는 윈도우 프로그램들.
    public func processes() -> [pid_t] {
        guard let bottle = try? BottleStore(paths: paths).get(Self.environmentName) else { return [] }
        return ProcessTable.processes(ofPrefix: bottle.url)
    }

    // MARK: 찾기

    private func open() throws -> (runner: WineRunner, bottle: Bottle) {
        let bottle = try BottleStore(paths: paths).get(Self.environmentName)
        let engine = try EngineStore(paths: paths).engine(bottle.settings.engineID)
        return (WineRunner(paths: paths, engine: engine, bottle: bottle), bottle)
    }

    private func steamFolder(in bottle: Bottle) -> URL { bottle.driveC.appending(path: "Program Files (x86)/Steam") }
    private func steamProgram(in bottle: Bottle) -> URL { steamFolder(in: bottle).appending(path: "steam.exe") }
    /// 받다 만 파일도 이름은 steam.exe다. 진짜 윈도우 실행 파일인지 본다(highball#245).
    private func isSteamInstalled(in bottle: Bottle) -> Bool { PEExportName.isWindowsExecutable(at: steamProgram(in: bottle)) }
}
