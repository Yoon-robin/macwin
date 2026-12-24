import AppKit
import MacwinCore
import SwiftUI

@main
struct MacwinApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        Window("macwin", id: "main") {
            MainView(model: delegate.model)
                .task { await delegate.model.watch() }
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .appInfo) {
                Button("macwin에 관하여", action: showAbout)
            }
            CommandGroup(replacing: .help) {
                Button("기록 폴더 열기") { delegate.model.openLogs() }
            }
        }
    }

    private func showAbout() {
        let credits = """
        CS2를 맥에서 하려고 만든 앱이에요.
        gauthierpiarrette의 Highball을 고쳐 만들었고, \
        Highball과 똑같이 GPL-3.0으로 공개해요.
        Valve와는 관계가 없어요.
        """
        let style = NSMutableParagraphStyle()
        style.alignment = .center
        NSApp.orderFrontStandardAboutPanel(options: [
            .credits: NSAttributedString(string: credits, attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: style,
            ]),
        ])
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel(host: GameHost(resources: Bundle.main.resourceURL ?? Bundle.main.bundleURL))

    /// 창을 닫아도 게임은 계속 돈다. 아무것도 안 돌 때만 앱도 같이 끝난다.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        model.activity == nil && !model.host.isRunning()
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard model.activity != nil || model.host.isRunning() else { return .terminateNow }
        let alert = NSAlert()
        alert.messageText = model.snapshot.isPlaying ? "CS2가 켜져 있어요" : "스팀이나 설치가 아직 돌고 있어요"
        alert.informativeText = "macwin을 끝내면 스팀과 CS2도 같이 꺼져요. 받던 파일은 다음에 이어서 받아요."
        alert.addButton(withTitle: "모두 끄고 끝내기")
        alert.addButton(withTitle: "취소")
        guard alert.runModal() == .alertFirstButtonReturn else { return .terminateCancel }
        let host = model.host
        Task {
            if host.isRunning() { try? await host.stopAll() }
            NSApp.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }
}
