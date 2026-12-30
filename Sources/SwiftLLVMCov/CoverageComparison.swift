/// What changed between two reports, for example between `main` and a pull request.
///
/// - Since: 0.1.0
public struct CoverageComparison: Hashable, Sendable {
    /// A file whose line coverage changed, or that is new or gone.
    ///
    /// - Since: 0.1.0
    public struct FileChange: Hashable, Sendable {
        /// The path relative to the package.
        ///
        /// - Since: 0.1.0
        public var path: String
        /// The lines before, `nil` for a new file.
        ///
        /// - Since: 0.1.0
        public var before: CoverageMetric?
        /// The lines now, `nil` for a file that is gone.
        ///
        /// - Since: 0.1.0
        public var after: CoverageMetric?
    }

    /// The report to compare with.
    ///
    /// - Since: 0.1.0
    public var baseline: CoverageSummary
    /// The files with another line coverage, by path.
    ///
    /// - Since: 0.1.0
    public var changedFiles: [FileChange]

    /// Compares a report with an earlier one.
    ///
    /// - Since: 0.1.0
    public init(_ report: CoverageReport, with baseline: CoverageSummary) {
        self.baseline = baseline
        let before = Dictionary(baseline.files.map { ($0.path, $0.lines) }) { first, _ in first }
        let after = Dictionary(report.files.map { ($0.path, $0.lines) }) { first, _ in first }
        changedFiles = Set(before.keys).union(after.keys).sorted()
            .map { FileChange(path: $0, before: before[$0], after: after[$0]) }
            .filter { $0.before != $0.after }
    }

    /// The difference of two metrics in percentage points, such as `+1.2`, `-0.4` or `±0`.
    /// `n/a` if one of them has nothing to run.
    ///
    /// - Since: 0.1.0
    public static func change(from before: CoverageMetric, to after: CoverageMetric) -> String {
        guard let old = before.percent, let new = after.percent else { return "n/a" }
        let tenths = Int(((new - old) * 10).rounded())
        // A small loss must not look like none.
        guard tenths != 0 else { return new == old ? "±0" : (new > old ? "+<0.1" : "-<0.1") }
        return "\(tenths > 0 ? "+" : "-")\(abs(tenths) / 10).\(abs(tenths) % 10)"
    }
}
