import Foundation

/// The output of `swift -print-target-info`, as far as needed.
private struct TargetInfo: Decodable {
    struct Paths: Decodable { var runtimeResourcePath: String }

    var paths: Paths
}

/// Runs `swift` and the tools next to it.
enum Toolchain {
    /// Runs `swift` with output that is only for the reader.
    static func run(_ arguments: [String]) throws {
        try run(["swift"] + arguments, name: "swift")
    }

    /// Runs `swift` and returns what it prints. Its errors and warnings go to standard error.
    static func output(_ arguments: [String]) throws -> Data {
        try output(["swift"] + arguments, name: "swift")
    }

    /// Runs a tool of the toolchain, such as `clang`, with output that is only for the reader.
    static func run(tool: String, _ arguments: [String]) throws {
        try run([path(of: tool)] + arguments, name: tool)
    }

    /// Runs a tool of the toolchain and returns what it prints.
    static func output(tool: String, _ arguments: [String]) throws -> Data {
        try output([path(of: tool)] + arguments, name: tool)
    }

    /// The tool that belongs to `swift`: another version may not read the coverage data.
    private static func path(of tool: String) throws -> String {
        let info = try JSONDecoder().decode(TargetInfo.self, from: output(["-print-target-info"]))
        // usr/lib/swift → usr/bin
        let path = URL(fileURLWithPath: info.paths.runtimeResourcePath, isDirectory: true)
            .deletingLastPathComponent().deletingLastPathComponent().appending(path: "bin/\(tool)")
            .path(percentEncoded: false)
        return FileManager.default.isExecutableFile(atPath: path) ? path : tool
    }

    private static func run(_ command: [String], name: String) throws {
        let process = makeProcess(command)
        process.standardOutput = FileHandle.standardError
        try process.run()
        process.waitUntilExit()
        try check(process, command, name)
    }

    private static func output(_ command: [String], name: String) throws -> Data {
        let process = makeProcess(command)
        let pipe = Pipe()
        process.standardOutput = pipe
        try process.run()
        // Read before waiting: a full pipe would stop the command forever.
        let data = try pipe.fileHandleForReading.readToEnd() ?? Data()
        process.waitUntilExit()
        try check(process, command, name)
        return data
    }

    private static func makeProcess(_ command: [String]) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = command
        // Measured programs tell their children that the folder for the data exists. If this runs within one, that
        // isn't true for the package measured here, and continuous mode would write nothing.
        process.environment = ProcessInfo.processInfo.environment.filter { $0.key != "__LLVM_PROFILE_RT_INIT_ONCE" }
        return process
    }

    private static func check(_ process: Process, _ command: [String], _ name: String) throws {
        guard process.terminationReason == .exit, process.terminationStatus == 0 else {
            let text = ([name] + command.dropFirst()).joined(separator: " ")
            throw CoverageError.commandFailed(command: text, status: process.terminationStatus)
        }
    }
}
