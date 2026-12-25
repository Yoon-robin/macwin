import AppKit

/// 스팀이나 게임이 화면에 띄운 창.
struct ProgramWindow {
    let id: CGWindowID
    let owner: pid_t
    let size: CGSize

    /// 이 프로세스들의 창을 큰 것부터 준다. 알림이나 업데이트 표시처럼 작은 창은 뺀다.
    static func onScreen(of processes: [pid_t]) -> [ProgramWindow] {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return list.compactMap { info in
            guard let owner = info[kCGWindowOwnerPID as String] as? pid_t, processes.contains(owner),
                  let id = info[kCGWindowNumber as String] as? CGWindowID,
                  let bounds = info[kCGWindowBounds as String] as? NSDictionary,
                  let frame = CGRect(dictionaryRepresentation: bounds as CFDictionary), frame.width >= 400, frame.height >= 300 else { return nil }
            return ProgramWindow(id: id, owner: owner, size: frame.size)
        }
        .sorted { $0.size.width * $0.size.height > $1.size.width * $1.size.height }
    }

    /// macOS 14부터는 앞에 있는 앱이 자리를 넘겨야만 다른 앱이 앞으로 나온다.
    @MainActor func bringForward() {
        NSRunningApplication(processIdentifier: owner)?.activate(from: .current, options: [])
    }
}
