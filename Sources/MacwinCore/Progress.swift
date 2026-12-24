import Foundation

public enum SetupProgress: Equatable, Sendable {
    case rosetta
    case engine(Transfer?)
    case windows
    case steam
}

/// 스팀이 첫 실행 때 출력하는 줄에서 읽은 진행 상황.
public enum SteamProgress: Equatable, Sendable {
    case downloading(Transfer)
    case unpacking
    case launching

    public init?(line: String) {
        if let match = line.firstMatch(of: #/Downloading update \(([\d,]+) of ([\d,]+) KB\)/#),
           let done = Self.bytes(match.1), let total = Self.bytes(match.2) {
            self = .downloading(Transfer(done: done, total: total))
        } else if line.contains("Extracting package") || line.contains("Installing update") {
            self = .unpacking
        } else if line.contains("Update complete") {
            self = .launching
        } else {
            return nil
        }
    }

    private static func bytes(_ kilobytes: Substring) -> Int64? {
        Int64(kilobytes.replacing(",", with: "")).map { $0 * 1024 }
    }
}
