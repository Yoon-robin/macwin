import Foundation
import MacwinCore

/// 화면 한 장에 들어갈 글. 상태마다 하나씩이다.
struct StageText: Equatable {
    var title: String
    var message: String

    @MainActor
    init(_ model: AppModel) {
        if let activity = model.activity {
            self.init(activity, question: model.snapshot.question != nil)
        } else {
            self.init(model.stage, snapshot: model.snapshot)
        }
    }

    init(_ stage: Stage, snapshot: Snapshot) {
        switch stage {
        case .install:
            title = "맥에서 CS2 하기"
            message = "윈도우용 스팀과 CS2를 돌릴 준비를 해요.\n인터넷 속도에 따라 5분에서 30분쯤 걸려요."
        case .signIn where snapshot.isSteamRunning:
            title = "스팀에 로그인하세요"
            message = "스팀 창에서 로그인하고 '로그인 정보 저장'을 켜 두세요. 창이 안 보이면 1~2분만 기다려 보세요. 맥이 마이크나 네트워크를 물으면 원하는 대로 고르면 돼요."
        case .signIn:
            title = "스팀에 로그인하세요"
            message = "스팀을 열어 로그인하세요. 처음에는 스팀이 한 번 저절로 꺼지기도 해요. 그때는 다시 열면 돼요."
        case .getGame:
            title = "이제 CS2를 받으세요"
            message = "누르면 스팀에 설치 창이 떠요. 약 72GB를 받아서 인터넷이 빨라도 오래 걸려요."
        case .downloading where snapshot.isSteamRunning:
            title = "CS2를 받고 있어요"
            message = "다 받으면 여기에서 바로 플레이할 수 있어요. 받는 동안에는 맥이 잠들지 않아요."
        case .downloading:
            title = "CS2를 덜 받았어요"
            message = "스팀을 열면 멈춘 곳부터 이어서 받아요."
        case .ready:
            title = "플레이할 준비가 됐어요"
            message = "처음 몇 분은 화면이 끊길 수 있어요. 그래픽을 맥에 맞게 바꾸는 중이라 곧 부드러워져요."
        case .playing:
            title = "CS2를 하고 있어요"
            message = "끝낼 때는 게임 메뉴에서 나가세요. 이 창은 닫아도 괜찮아요."
        }
    }

    init(_ activity: AppModel.Activity, question: Bool) {
        switch activity {
        case .settingUp(.rosetta):
            title = "로제타를 설치하고 있어요"
            message = "인텔용 프로그램을 애플 칩에서 돌려 주는 애플의 도구예요."
        case .settingUp(.engine):
            title = "엔진을 받고 있어요"
            message = "윈도우 프로그램과 그래픽을 맥에서 돌리는 부분이에요. 약 280MB예요."
        case .settingUp(.windows):
            title = "윈도우 환경을 만들고 있어요"
            message = "몇 분 걸려요. 그동안 다른 일을 해도 돼요."
        case .settingUp(.steam):
            title = "스팀을 설치하고 있어요"
            message = "Valve 서버에서 윈도우용 스팀을 받아 설치해요."
        case .openingSteam(nil):
            title = "스팀을 켜고 있어요"
            message = "처음에는 스스로 업데이트하느라 오래 걸릴 수 있어요. 조용해도 멈춘 게 아니에요."
        case .openingSteam(.downloading):
            title = "스팀이 업데이트를 받고 있어요"
            message = "다 받으면 압축을 풀고 로그인 창을 띄워요."
        case .openingSteam(.unpacking):
            title = "스팀이 압축을 풀고 있어요"
            message = "여기가 가장 오래 걸려요. 멈춘 것처럼 보여도 그대로 두세요."
        case .openingSteam(.launching):
            title = "스팀 창을 띄우고 있어요"
            message = "곧 로그인 창이 나와요."
        case .requestingGame:
            title = "스팀에 설치 창을 띄우고 있어요"
            message = "스팀 창에서 설치를 눌러 주세요."
        case .startingGame where question:
            title = "스팀이 답을 기다리고 있어요"
            message = "스팀 창에 뜬 안내를 확인하면 CS2가 이어서 켜져요."
        case .startingGame:
            title = "CS2를 켜고 있어요"
            message = "스팀이 꺼져 있었다면 2~3분 걸려요."
        case .stopping:
            title = "모두 끄고 있어요"
            message = "스팀과 윈도우 환경을 정리해요."
        }
    }
}

extension AppModel.Activity {
    /// 얼마나 됐는지 아는 일만 막대를 채운다. 나머지는 도는 표시만 한다.
    var transfer: Transfer? {
        switch self {
        case .settingUp(.engine(let transfer)): transfer
        case .openingSteam(.downloading(let transfer)): transfer
        default: nil
        }
    }
}
