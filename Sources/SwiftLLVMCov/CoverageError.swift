/// Why no report could be made.
///
/// - Since: 0.1.0
public enum CoverageError: Error, Hashable, Sendable, CustomStringConvertible {
    /// A command of the Swift toolchain failed; its own output says why.
    ///
    /// - Since: 0.1.0
    case commandFailed(command: String, status: Int32)
    /// There is no coverage data at this path.
    ///
    /// - Since: 0.1.0
    case noCoverageData(path: String)
    /// The data holds no file that belongs to the chosen sources.
    ///
    /// - Since: 0.1.0
    case nothingMeasured
    /// All files in the data are outside of the folder, for example because they were measured on another computer.
    ///
    /// - Since: 0.3.0
    case nothingBelow(directory: String, example: String)
    /// Several exports hold data of the same file.
    ///
    /// - Since: 0.3.0
    case measuredTwice(path: String)
    /// The package has no source target of this name.
    ///
    /// - Since: 0.1.0
    case unknownTarget(name: String, available: [String])
    /// The file is no `llvm-cov export` JSON.
    ///
    /// - Since: 0.1.0
    case notAnLLVMExport(type: String)
    /// The summary was written by a version with another file format.
    ///
    /// - Since: 0.1.0
    case unsupportedSummary(version: Int)

    /// A sentence for the terminal.
    ///
    /// - Since: 0.1.0
    public var description: String {
        switch self {
        case .commandFailed(let command, let status):
            "'\(command)' failed with exit code \(status)"
        case .noCoverageData(let path):
            "there is no coverage data at \(path); run the tests with coverage first"
        case .nothingMeasured:
            "the coverage data holds none of the chosen source files"
        case .nothingBelow(let directory, let example):
            "the coverage data holds no file below \(directory), but for example \(example); "
                + "if it was measured somewhere else, use --path-prefix-map"
        case .measuredTwice(let path):
            "\(path) is in more than one input; leave it out with a target path or a regular expression, "
                + "or export both runs together: merge them with llvm-profdata and pass llvm-cov each program"
        case .unknownTarget(let name, let available):
            "there is no source target '\(name)'; the package has: \(available.joined(separator: ", "))"
        case .notAnLLVMExport(let type):
            "expected the JSON of 'llvm-cov export', found '\(type)'"
        case .unsupportedSummary(let version):
            "the summary has format version \(version), this version reads \(CoverageSummary.currentFormatVersion)"
        }
    }
}
