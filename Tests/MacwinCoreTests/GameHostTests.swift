import HighballKit
import XCTest
@testable import MacwinCore

/// 디스크에 놓인 파일만으로 단계를 바르게 읽는지 본다.
final class GameHostTests: XCTestCase {
    private let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private var home: URL!

    override func setUp() { home = FileManager.default.temporaryDirectory.appending(path: "macwin-\(UUID().uuidString)") }
    override func tearDown() { try? FileManager.default.removeItem(at: home) }

    private func host(at stage: String) throws -> GameHost {
        let script = Process()
        script.executableURL = root.appending(path: "Scripts/fake-home.sh")
        script.arguments = [home.path, stage]
        try script.run()
        script.waitUntilExit()
        XCTAssertEqual(script.terminationStatus, 0)
        return GameHost(resources: root.appending(path: "Resources"), home: home)
    }

    func testReadsEveryStageFromDisk() throws {
        XCTAssertEqual(Stage(try host(at: "install").snapshot()), .install)
        XCTAssertEqual(Stage(try host(at: "signIn").snapshot()), .signIn)
        XCTAssertEqual(Stage(try host(at: "getGame").snapshot()), .getGame)
        XCTAssertEqual(Stage(try host(at: "downloading").snapshot()), .downloading(Transfer(done: 30_000_000_000, total: 60_000_000_000)))
        XCTAssertEqual(Stage(try host(at: "ready").snapshot()), .ready)
    }

    /// 받다 만 steam.exe나 빠진 엔진 파일을 "설치됨"으로 보면 다시 설치할 길이 없다.
    func testABrokenInstallAsksForSetupAgain() throws {
        let host = try host(at: "ready")
        let steam = home.appending(path: "bottles/CS2/drive_c/Program Files (x86)/Steam/steam.exe")
        let whole = try Data(contentsOf: steam)
        try Data().write(to: steam)
        XCTAssertEqual(Stage(host.snapshot()), .install)
        try whole.write(to: steam)
        XCTAssertEqual(Stage(host.snapshot()), .ready)
        let engines = try FileManager.default.contentsOfDirectory(at: home.appending(path: "engines"), includingPropertiesForKeys: nil)
        try FileManager.default.removeItem(at: engines[0].appending(path: "engine/bin/wine"))
        XCTAssertEqual(Stage(host.snapshot()), .install)
    }

    func testFreeSpaceIsKnownBeforeTheFolderExists() throws {
        XCTAssertGreaterThan(try XCTUnwrap(try host(at: "install").snapshot().freeBytes), 0)
        XCTAssertFalse(GameHost(resources: root, home: home).isRunning())
    }

    /// 앱에 넣는 엔진 목록과 스팀 설치 순서가 읽히고, 이 앱이 쓰는 DXMT를 고른다.
    func testBundledFilesLoad() throws {
        let manifest = try EngineManifest.load(from: root.appending(path: "spike/engine-manifest.json"))
        try manifest.validate()
        XCTAssertTrue(manifest.requiresRosetta)
        XCTAssertNotNil(manifest.components["dxmt"])
        XCTAssertEqual(try Recipe.load(from: root.appending(path: "Resources/steam.json")).renderer, .dxmt)
    }

    func testMacwinKeepsItsOwnFolder() {
        XCTAssertEqual(HighballPaths.defaultHome.lastPathComponent, "macwin")
    }
}

final class FailureTests: XCTestCase {
    func testAFailureNamesItsRemedy() {
        XCTAssertEqual(Failure(URLError(.timedOut)).remedy, .retry)
        XCTAssertEqual(Failure(HighballError.engineDamaged(engine: "r30", files: ["ntdll.dll"])).remedy, .reinstallEngine)
        XCTAssertEqual(Failure(GameHostError.timedOut).remedy, .restartSteam)
    }

    func testAnUnknownErrorKeepsItsOriginalWords() {
        XCTAssertTrue(Failure(HighballError.failed("wineboot said no")).detail.contains("wineboot said no"))
    }
}
