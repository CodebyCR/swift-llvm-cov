extension CoverageReport {
    /// The report as LCOV, which editors and coverage services read. Paths are relative to the package.
    /// Each line counts once here, whatever ``lineCounting`` says, because LCOV lists the single lines.
    ///
    /// - Since: 0.1.0
    public func lcov() -> String {
        files.map { file in
            var lines = ["SF:\(file.path)", "FNF:\(file.functions.total)", "FNH:\(file.functions.covered)"]
            lines += file.lineCounts.map { "DA:\($0.line),\($0.hits)" }
            lines += ["LF:\(file.linesOnce.total)", "LH:\(file.linesOnce.covered)", "end_of_record"]
            return lines.joined(separator: "\n") + "\n"
        }
        .joined()
    }
}
