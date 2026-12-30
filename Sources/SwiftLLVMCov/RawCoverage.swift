import Foundation

/// The folder into which SwiftPM collects the coverage data of a test run.
///
/// SwiftPM merges and exports the data only if all tests passed. After a failed run the raw files are still
/// there, and this does the remaining steps the way SwiftPM does them.
struct RawCoverage {
    /// The folder with the `.profraw` files, within the folder of the built products.
    var folder: URL

    /// Removes the data of earlier runs, so a run that doesn't get as far as testing isn't mistaken for one that did.
    func clear() throws {
        for file in files(["profraw", "profdata", "json"]) { try FileManager.default.removeItem(at: file) }
    }

    /// The JSON of `llvm-cov export`, or `nil` if no test process left any data.
    func export(package: PackageDescription) throws -> Data? {
        let rawFiles = files(["profraw"])
        let binaries = testBinaries(of: package)
        guard !rawFiles.isEmpty, let first = binaries.first else { return nil }
        let merged = folder.appending(path: "swift-llvm-cov.profdata").path(percentEncoded: false)
        // A process that was killed while writing leaves a broken file; the others still count.
        try Toolchain.run(
            tool: "llvm-profdata",
            ["merge", "-sparse", "-failure-mode=all"] + rawFiles.map { $0.path(percentEncoded: false) } + ["-o", merged]
        )
        return try Toolchain.output(
            tool: "llvm-cov",
            ["export", "-instr-profile=\(merged)", first] + binaries.dropFirst().flatMap { ["-object", $0] }
        )
    }

    /// The built tests. SwiftPM makes one bundle for the package or one for each test target, depending on its
    /// build system; on Linux these are plain files.
    private func testBinaries(of package: PackageDescription) -> [String] {
        let products = folder.deletingLastPathComponent()
        let names = ["\(package.name)PackageTests"] + package.targets.filter { $0.type == "test" }.map(\.name)
        return names.compactMap { name in
            ["\(name).xctest/Contents/MacOS/\(name)", "\(name).xctest", "\(name).so"]
                .map { products.appending(path: $0) }
                .first { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }?
                .path(percentEncoded: false)
        }
    }

    private func files(_ extensions: Set<String>) -> [URL] {
        let content = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        return (content ?? []).filter { extensions.contains($0.pathExtension) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }
}
