import Foundation
import HighballKit

enum GameHostError: Error {
    /// 로제타 설치가 실패했다. macOS가 한 말을 담는다.
    case rosetta(String)
    case steamNotInstalled
    /// 띄운 프로그램이 뜨지 못하고 끝났다.
    case ended(log: URL)
    case timedOut
}

/// 사용자에게 보여 줄 실패: 무슨 일인지, 무엇을 하면 되는지.
public struct Failure: Equatable, Sendable {
    public enum Remedy: Equatable, Sendable { case retry, reinstallEngine, restartSteam }

    public let title: String
    public let advice: String
    public let remedy: Remedy
    /// 원래 오류 글. 화면에서는 접어 둔다.
    public let detail: String

    public init(_ error: any Error) {
        detail = String(describing: error)
        switch error {
        case GameHostError.rosetta:
            title = "로제타를 설치하지 못했어요"
            advice = "애플 서버에 닿지 않을 때 자주 생겨요. VPN을 끄고 인터넷 연결을 확인한 뒤 다시 해 보세요."
            remedy = .retry
        case GameHostError.steamNotInstalled:
            title = "스팀 설치가 끝나지 않았어요"
            advice = "설치 프로그램이 도중에 멈췄어요. 다시 하면 스팀만 새로 받아요."
            remedy = .retry
        case GameHostError.ended:
            title = "스팀이 바로 꺼졌어요"
            advice = "첫 업데이트 때 가끔 생기는 일이에요. 다시 켜면 멈춘 곳부터 이어서 해요."
            remedy = .restartSteam
        case GameHostError.timedOut:
            title = "6분을 기다려도 CS2가 켜지지 않았어요"
            advice = "스팀이 로그인이나 업데이트를 기다리고 있을 수 있어요. 스팀을 껐다 켜서 창에 뜬 것을 확인해 보세요."
            remedy = .restartSteam
        case HighballError.engineDamaged:
            title = "엔진 파일이 없어졌어요"
            advice = "백신 앱이 지웠을 수 있어요. 엔진을 다시 설치하세요. 받아 둔 게임은 그대로 있어요."
            remedy = .reinstallEngine
        case HighballError.checksumMismatch:
            title = "받은 파일이 깨졌어요"
            advice = "내려받는 도중에 바뀌거나 잘렸어요. 다시 하면 그 파일을 새로 받아요."
            remedy = .retry
        case is URLError:
            title = "내려받지 못했어요"
            advice = "인터넷 연결을 확인하고 다시 해 보세요. 받던 곳부터 이어서 받아요."
            remedy = .retry
        case let error as CocoaError where error.code == .fileWriteOutOfSpace:
            title = "저장 공간이 모자라요"
            advice = "맥의 저장 공간을 비우고 다시 해 보세요."
            remedy = .retry
        default:
            title = "문제가 생겼어요"
            advice = "다시 해 보고, 그래도 안 되면 기록 폴더의 가장 최근 파일을 확인해 보세요."
            remedy = .retry
        }
    }
}
