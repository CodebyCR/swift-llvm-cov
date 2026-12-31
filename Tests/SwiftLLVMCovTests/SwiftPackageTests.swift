import Foundation
import Testing

@testable import SwiftLLVMCov

/// Runs the real toolchain on small packages.
@Suite("Measuring a package", .serialized)
struct SwiftPackageTests {
    @Test("From the tests to the report")
    func endToEnd() throws {
        let folder = try makePackage(expected: 1)
        defer { try? FileManager.default.removeItem(at: folder) }
        let package = SwiftPackage(directory: folder)
        let dataFile = try package.test()
        let report = try package.report(dataFile: dataFile)
        #expect(try package.report() == report, "SwiftPM names the same file")
        #expect(report.name == "Demo")
        #expect(report.files.map(\.path) == ["Sources/Demo/Demo.swift"])
        #expect(report.lines == CoverageMetric(covered: 5, total: 6))
        #expect(report.files.first?.uncoveredLines == [3])
        #expect(report.unmeasuredFiles == ["Sources/Tool/main.swift"])
    }

    @Test("A failing test is an error, but what the tests covered is still reported")
    func failingTest() throws {
        let folder = try makePackage(expected: 2)
        defer { try? FileManager.default.removeItem(at: folder) }
        let package = SwiftPackage(directory: folder)
        #expect(throws: CoverageError.self) { try package.test() }
        let report = try package.report()
        #expect(report.lines == CoverageMetric(covered: 5, total: 6))
        #expect(report.files.first?.uncoveredLines == [3])
    }

    @Test("If the build fails, the data of the run before isn't reported")
    func failingBuild() throws {
        let folder = try makePackage(expected: 1)
        defer { try? FileManager.default.removeItem(at: folder) }
        let package = SwiftPackage(directory: folder)
        try package.test()
        try Data("import Missing\n".utf8).write(to: folder.appending(path: "Sources/Demo/Broken.swift"))
        #expect(throws: CoverageError.self) { try package.test() }
        #expect(throws: CoverageError.self) { try package.report() }
    }

    @Test("Continuous mode measures a process that crashes", arguments: [true, false])
    func crash(inExitTest: Bool) throws {
        let test =
            inExitTest
            ? "await #expect(processExitsWith: .failure) { _ = value(4) }"
            : "try await Task.sleep(for: .milliseconds(1)); _ = value(4)"
        let folder = try makePackage(expected: 1, crashingTest: test)
        defer { try? FileManager.default.removeItem(at: folder) }
        let package = SwiftPackage(directory: folder)
        if inExitTest {
            try package.test(continuousMode: true)
        } else {
            #expect(throws: CoverageError.self) { try package.test(continuousMode: true) }
        }
        let report = try package.report()
        #expect(report.files.first?.uncoveredLines.isEmpty == true)
    }

    /// A package whose function returns 1 for 0. The folder name has a space, a common trap for scripts.
    ///
    /// With a `crashingTest`, it stops the process for numbers above 3 instead of returning 4.
    private func makePackage(expected: Int, crashingTest: String? = nil) throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appending(path: "llvm cov \(UUID().uuidString)")
        let files = [
            "Package.swift": """
            // swift-tools-version: 6.2
            import PackageDescription
            let package = Package(name: "Demo", platforms: [.macOS(.v14)], targets: [
                .target(name: "Demo"), .executableTarget(name: "Tool"),
                .testTarget(name: "DemoTests", dependencies: ["Demo"]),
            ])
            """,
            "Sources/Demo/Demo.swift": """
            public func value(_ x: Int) -> Int {
                if x > 3 {
                    \(crashingTest == nil ? "return 4" : #"fatalError("too large")"#)
                }
                return 1
            }
            """,
            "Sources/Tool/main.swift": "print(1)\n",
            "Tests/DemoTests/DemoTests.swift": """
            import Demo
            import Testing
            @Test func demo() { #expect(value(0) == \(expected)) }
            \(crashingTest.map { "@Test func crash() async throws { \($0) }" } ?? "")
            """
        ]
        for (path, text) in files {
            let file = folder.appending(path: path)
            try FileManager.default.createDirectory(
                at: file.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try Data(text.utf8).write(to: file)
        }
        return folder
    }
}
