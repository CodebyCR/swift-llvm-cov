extension CoverageReport {
    /// The report as a table for the terminal. A package with several targets gets a line for each of them.
    ///
    /// - Parameters:
    ///   - color: Whether to color it with ANSI codes.
    ///   - showsMissingLines: Whether to list the lines that never ran below each file.
    ///   - comparison: Adds what changed since another report.
    /// - Since: 0.1.0
    public func text(
        color: Bool = false,
        showsMissingLines: Bool = false,
        comparison: CoverageComparison? = nil
    ) -> String {
        let targets = targetNames.count > 1 ? targets : []
        let width = (files.map(\.path.count) + targets.map(\.name.count) + ["Total".count]).max() ?? 0
        func row(_ name: String, _ metric: CoverageMetric) -> String {
            let percent = metric.total == 0 ? metric.formattedPercent : "\(metric.formattedPercent) %"
            return [
                name.padded(to: width),
                Self.bar(metric, color: color),
                percent.leftPadded(to: 7),
                "\(metric.covered)/\(metric.total)"
            ]
            .joined(separator: "  ")
        }

        var output: [String] = []
        for file in files {
            output.append(row(file.path, file.lines))
            if showsMissingLines, !file.uncoveredLines.isEmpty {
                output.append("  missing: \(lineRanges(file.uncoveredLines))")
            }
        }
        let separator = String(repeating: "─", count: width + 34)
        output.append(separator)
        if !targets.isEmpty { output += targets.map { row($0.name, $0.lines) } + [separator] }
        output.append(row("Total", lines))
        output.append("Functions \(functions.formattedPercent) %, regions \(regions.formattedPercent) %")
        if lineCounting == .llvm { output.append("Lines are counted like in llvm-cov report and Xcode") }
        if let comparison {
            let change = CoverageComparison.change(from: comparison.baseline.lines, to: lines)
            output.append("Lines since the baseline: \(change) points, \(comparison.changedFiles.count) files changed")
        }
        if !unmeasuredFiles.isEmpty {
            output.append("")
            output.append("Not in the measurement (no test links them, or nothing in them runs):")
            output += unmeasuredFiles.map { "  \($0)" }
        }
        return output.joined(separator: "\n") + "\n"
    }

    private static func bar(_ metric: CoverageMetric, color: Bool) -> String {
        let width = 14
        let filled = metric.total == 0 ? 0 : metric.covered * width / metric.total
        let bar = String(repeating: "█", count: filled)
        let rest = String(repeating: "░", count: width - filled)
        guard color else { return bar + rest }
        return "\u{1B}[\(CoverageLevel(metric).ansiColor)m\(bar)\u{1B}[2m\(rest)\u{1B}[0m"
    }
}

extension String {
    fileprivate func padded(to width: Int) -> String {
        self + String(repeating: " ", count: Swift.max(0, width - count))
    }

    fileprivate func leftPadded(to width: Int) -> String {
        String(repeating: " ", count: Swift.max(0, width - count)) + self
    }
}
