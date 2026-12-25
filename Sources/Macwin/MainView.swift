import MacwinCore
import SwiftUI

struct MainView: View {
    let model: AppModel
    @AppStorage("hasReadMatchWarning") private var hasReadMatchWarning = false
    @State private var isWarningAboutMatches = false

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            VStack(alignment: .leading, spacing: 0) {
                if model.hasLooked { content } else { ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity) }
            }
            .padding(28)
            .frame(width: 460, alignment: .leading)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 440)
        .alert("경쟁전은 제재를 받을 수 있어요", isPresented: $isWarningAboutMatches) {
            Button("알겠어요, 플레이") { hasReadMatchWarning = true; model.play() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("이런 방식으로 맥에서 하다가 VAC Live 경쟁전 제한을 두 번 받았다는 사람이 있어요. 원인은 밝혀지지 않았고, Valve가 허용한다고 밝힌 적도 없어요. 아끼는 계정이라면 경쟁전은 윈도우 PC에서 하세요.")
        }
    }

    // MARK: 왼쪽

    private var sidebar: some View {
        VStack(spacing: 26) {
            CrosshairView(completedSteps: model.stage.completedSteps, isBusy: model.activity != nil)
            HStack(spacing: 12) {
                ForEach(Array(CrosshairView.stepNames.enumerated()), id: \.offset) { step, name in
                    Text(name)
                        .font(.callout.weight(step == model.stage.completedSteps ? .semibold : .regular))
                        .foregroundStyle(step < model.stage.completedSteps ? Color.sight : .white.opacity(step == model.stage.completedSteps ? 1 : 0.55))
                }
            }
            .accessibilityHidden(true)
        }
        .frame(width: 260)
        .frame(maxHeight: .infinity)
        .background(Color.range)
    }

    // MARK: 오른쪽

    @ViewBuilder private var content: some View {
        let text = StageText(model)
        Text(text.title).font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
        Text(text.message)
            .font(.body).foregroundStyle(.secondary).lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 8)
        progress.padding(.top, 18)
        actions.padding(.top, 18)
        Spacer(minLength: 16)
        notices
        Divider().padding(.vertical, 14)
        footer
    }

    @ViewBuilder private var progress: some View {
        if let activity = model.activity {
            transferBar(activity.transfer)
        } else if case .downloading(let transfer) = model.stage, model.snapshot.isSteamRunning {
            transferBar(transfer)
        }
    }

    @ViewBuilder private func transferBar(_ transfer: Transfer?) -> some View {
        if let transfer {
            ProgressView(value: transfer.fraction) { EmptyView() } currentValueLabel: {
                Text("\(transfer.done.formatted(.byteCount(style: .file))) / \(transfer.total.formatted(.byteCount(style: .file)))")
                    .monospacedDigit()
            }
        } else {
            ProgressView().progressViewStyle(.linear)
        }
    }

    @ViewBuilder private var actions: some View {
        if let activity = model.activity {
            if activity.canStop { Button("멈추기") { model.stopAll() }.controlSize(.large) }
        } else {
            switch model.stage {
            case .install: primary("설치 시작") { model.setUp() }
            case .signIn:
                primary(model.snapshot.isSteamRunning ? "스팀 창 보기" : "스팀 열기") { model.openSteam() }
                    .accessibilityIdentifier("showSteam")
            case .getGame: primary("CS2 받기") { model.requestGame() }
            case .downloading: primary(model.snapshot.isSteamRunning ? "스팀 창 보기" : "이어서 받기") { model.openSteam() }
            case .ready: primary("플레이") { if hasReadMatchWarning { model.play() } else { isWarningAboutMatches = true } }
            case .playing: EmptyView()
            }
        }
    }

    private func primary(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(title).frame(minWidth: 132) }
            .buttonStyle(.borderedProminent)
            .controlSize(.extraLarge)
            .keyboardShortcut(.defaultAction)
    }

    @ViewBuilder private var notices: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let failure = model.failure {
                FailureNotice(failure: failure, solve: { model.solve(failure) }, dismiss: model.dismissFailure)
            } else if model.isMacSteamRunning, model.stage != .playing {
                Notice(symbol: "exclamationmark.triangle.fill", tint: .orange,
                       text: "맥용 스팀이 켜져 있으면 여기 스팀이 서버에 연결하지 못해요.") {
                    Button("맥용 스팀 끄기", action: model.quitMacSteam)
                }
            } else if model.isShortOfSpace, let free = model.snapshot.freeBytes {
                Notice(symbol: "internaldrive", tint: .orange,
                       text: "남은 공간이 \(free.formatted(.byteCount(style: .file)))예요. CS2를 받으려면 80GB쯤 필요해요. 스팀 설치 창에서 외장 디스크를 골라도 돼요.") { EmptyView() }
            } else if model.stage == .ready {
                Notice(symbol: "info.circle", tint: .secondary,
                       text: "경쟁전은 VAC 제재 위험이 있어요. 페이스잇은 맥에서 할 수 없어요.") { EmptyView() }
            }
        }
    }

    private var footer: some View {
        HStack {
            Button("스팀 열기") { model.openSteam() }
                .disabled(!model.snapshot.isInstalled || model.activity != nil)
            Button("모두 끄기") { model.stopAll() }
                .accessibilityIdentifier("stopAll")
                .disabled(!model.snapshot.isSteamRunning || model.activity == .stopping)
                .help("스팀과 CS2를 모두 꺼요. 화면이 멈췄을 때도 쓸 수 있어요.")
            Spacer()
            Button("기록 폴더") { model.openLogs() }.buttonStyle(.link)
        }
    }
}

private struct Notice<Action: View>: View {
    let symbol: String
    let tint: Color
    let text: String
    @ViewBuilder let action: Action

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(tint).accessibilityHidden(true)
            Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            action
        }
    }
}

private struct FailureNotice: View {
    let failure: Failure
    let solve: () -> Void
    let dismiss: () -> Void
    @State private var isShowingDetail = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(failure.title, systemImage: "xmark.octagon.fill").font(.headline).foregroundStyle(.red)
            Text(failure.advice).font(.callout).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button(remedyTitle, action: solve)
                Button("닫기", action: dismiss)
                Spacer()
                Button("자세히") { isShowingDetail = true }
                    .buttonStyle(.link)
                    .popover(isPresented: $isShowingDetail) {
                        ScrollView { Text(failure.detail).font(.caption.monospaced()).textSelection(.enabled).padding() }
                            .frame(width: 380, height: 180)
                    }
            }
        }
    }

    private var remedyTitle: String {
        switch failure.remedy {
        case .retry: "다시 하기"
        case .reinstallEngine: "엔진 다시 설치"
        case .restartSteam: "스팀 다시 켜기"
        }
    }
}
