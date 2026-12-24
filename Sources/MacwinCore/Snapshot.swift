import Foundation

/// 지금 이 맥에 무엇이 있고 무엇이 도는지. 디스크와 프로세스에서 읽은 사실만 담는다.
public struct Snapshot: Equatable, Sendable {
    /// 엔진, 윈도우 환경, 스팀이 모두 있다.
    public var isInstalled = false
    public var isSteamRunning = false
    /// 스팀이 첫 실행에서 받는 본체를 다 풀었다. 그 전에는 로그인 창이 뜨지 않는다.
    public var isSteamUnpacked = false
    /// 첫 실행이 본체를 푼 뒤 멈춰 버렸다(highball#9). 다시 켜면 풀린다.
    public var isFirstStartStuck = false
    public var hasSignedIn = false
    public var game = GameFiles.missing
    public var isPlaying = false
    /// 스팀이 창에 띄운 질문(약관 등)의 답을 기다린다.
    public var question: SteamQuestion?
    public var freeBytes: Int64?

    public init() {}
}

public struct SteamQuestion: Equatable, Sendable {
    /// 실행 시도 하나를 가리킨다. 같은 질문에 창을 두 번 띄우지 않으려고 쓴다.
    public let attempt: Int

    public init(attempt: Int) { self.attempt = attempt }
}

public struct Transfer: Equatable, Sendable {
    public let done: Int64
    public let total: Int64

    public init(done: Int64, total: Int64) { self.done = done; self.total = total }

    public var fraction: Double { total > 0 ? min(1, max(0, Double(done) / Double(total))) : 0 }
}

/// CS2 설치 상태.
public enum GameFiles: Equatable, Sendable {
    case missing
    /// 받는 중이거나 업데이트가 남았다. 스팀이 양을 아직 적지 않았으면 `nil`.
    case partial(Transfer?)
    case ready
}

/// 사용자가 다음에 할 일.
public enum Stage: Equatable, Sendable {
    case install, signIn, getGame, downloading(Transfer?), ready, playing

    public init(_ now: Snapshot) {
        if now.isPlaying { self = .playing; return }
        guard now.isInstalled else { self = .install; return }
        guard now.hasSignedIn else { self = .signIn; return }
        switch now.game {
        case .missing: self = .getGame
        case .partial(let transfer): self = .downloading(transfer)
        case .ready: self = .ready
        }
    }

    /// 끝난 단계 수: 설치, 로그인, 받기, 플레이.
    public var completedSteps: Int {
        switch self {
        case .install: 0
        case .signIn: 1
        case .getGame, .downloading: 2
        case .ready: 3
        case .playing: 4
        }
    }
}
