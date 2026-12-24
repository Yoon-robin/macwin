import Foundation

/// 스팀이 디스크에 남기는 CS2 기록을 읽는다.
public enum CounterStrike {
    public static let appID = 730
    static let folder = "Counter-Strike Global Offensive"
    /// 실제 설치 크기는 약 72GB다(2026-12). 받는 동안 쓸 자리를 조금 더 잡는다.
    public static let requiredBytes: Int64 = 80_000_000_000

    /// `steamapps` 폴더들에서 CS2의 설치 기록을 찾는다.
    static func files(in steamapps: [URL]) -> GameFiles {
        for directory in steamapps {
            let manifest = directory.appending(path: "appmanifest_\(appID).acf")
            if let text = try? String(contentsOf: manifest, encoding: .utf8) { return parse(manifest: text) }
        }
        return .missing
    }

    /// StateFlags 4가 "다 설치됨"이다. 다른 비트가 하나라도 있으면 받는 중이거나 업데이트가 남은 것이다.
    static func parse(manifest text: String) -> GameFiles {
        func number(_ key: String) -> Int64? {
            guard let field = try? Regex("\"\(key)\"\\s+\"(\\d+)\"", as: (Substring, Substring).self),
                  let match = text.firstMatch(of: field) else { return nil }
            return Int64(match.1)
        }
        if number("StateFlags") == 4 { return .ready }
        guard let total = number("BytesToDownload"), total > 0 else { return .partial(nil) }
        return .partial(Transfer(done: number("BytesDownloaded") ?? 0, total: total))
    }
}
