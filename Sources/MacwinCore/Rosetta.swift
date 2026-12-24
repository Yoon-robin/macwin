import Foundation

/// 인텔용 코드를 애플 칩에서 돌리는 애플의 번역기. 엔진이 인텔용이라 꼭 필요하다.
enum Rosetta {
    /// 파일이 있는지 보지 않고 인텔 프로그램을 실제로 돌려 본다. 파일은 있는데 실행이 안 되는 맥이 있었다(highball#101).
    static func isWorking() throws -> Bool {
        try run("/usr/bin/arch", ["-x86_64", "/usr/bin/true"]).status == 0
    }

    static func install() async throws {
        let result = try await Task.detached {
            try run("/usr/sbin/softwareupdate", ["--install-rosetta", "--agree-to-license"])
        }.value
        guard try isWorking() else { throw GameHostError.rosetta(result.output) }
    }

    private static func run(_ path: String, _ arguments: [String]) throws -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: output, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
