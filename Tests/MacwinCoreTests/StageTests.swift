import XCTest
@testable import MacwinCore

final class StageTests: XCTestCase {
    private func stage(_ change: (inout Snapshot) -> Void) -> Stage {
        var now = Snapshot()
        change(&now)
        return Stage(now)
    }

    func testEachStageAsksForTheFirstMissingThing() {
        XCTAssertEqual(stage { _ in }, .install)
        XCTAssertEqual(stage { $0.isInstalled = true }, .signIn)
        XCTAssertEqual(stage { $0.isInstalled = true; $0.hasSignedIn = true }, .getGame)
        XCTAssertEqual(stage { $0.isInstalled = true; $0.hasSignedIn = true; $0.game = .partial(nil) }, .downloading(nil))
        XCTAssertEqual(stage { $0.isInstalled = true; $0.hasSignedIn = true; $0.game = .ready }, .ready)
    }

    /// 게임이 떠 있으면 다른 기록이 무엇이라 하든 게임 중이다.
    func testARunningGameWins() {
        XCTAssertEqual(stage { $0.isInstalled = true; $0.hasSignedIn = true; $0.game = .partial(nil); $0.isPlaying = true }, .playing)
    }

    func testManifestWithOnlyTheInstalledFlagIsReady() {
        XCTAssertEqual(CounterStrike.parse(manifest: #""StateFlags" "4""#), .ready)
    }

    /// 6은 "설치됐지만 업데이트 필요"다. 이대로 켜면 업데이트부터 하느라 게임이 안 뜬다.
    func testPendingUpdateIsNotReady() {
        XCTAssertEqual(CounterStrike.parse(manifest: "\"StateFlags\"\t\t\"6\"\n\"BytesToDownload\"\t\t\"200\"\n\"BytesDownloaded\"\t\t\"50\""),
                       .partial(Transfer(done: 50, total: 200)))
    }

    func testDownloadWithoutSizesHasNoTransfer() {
        XCTAssertEqual(CounterStrike.parse(manifest: #""StateFlags" "1026" "BytesToDownload" "0""#), .partial(nil))
        XCTAssertEqual(CounterStrike.parse(manifest: ""), .partial(nil))
    }

    func testFractionStaysInRange() {
        XCTAssertEqual(Transfer(done: 5, total: 0).fraction, 0)
        XCTAssertEqual(Transfer(done: 9, total: 3).fraction, 1)
    }

    func testSteamOutputBecomesProgress() {
        XCTAssertEqual(SteamProgress(line: "[2026-12-24 10:00:00] Downloading update (1,024 of 235,520 KB)..."),
                       .downloading(Transfer(done: 1_048_576, total: 241_172_480)))
        XCTAssertEqual(SteamProgress(line: "Extracting package..."), .unpacking)
        XCTAssertEqual(SteamProgress(line: "Update complete, launching Steam..."), .launching)
        XCTAssertNil(SteamProgress(line: "0024:fixme:ntdll:something"))
    }
}
