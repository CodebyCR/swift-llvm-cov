extension CoverageReport {
    /// The report as GitHub Markdown, for the summary of a workflow or a comment in a pull request.
    ///
    /// - Parameter comparison: Adds what changed since another report.
    /// - Since: 0.1.0
    public func markdown(comparison: CoverageComparison? = nil) -> String {
        var output = ["### Code coverage: \(lines.formattedPercent) %", ""]
        let metrics = [
            ("Lines", lines, comparison?.baseline.lines),
            ("Functions", functions, comparison?.baseline.functions),
            ("Regions", regions, comparison?.baseline.regions)
        ]
        output.append(comparison == nil ? "| | Coverage | Covered |" : "| | Coverage | Covered | Change |")
        output.append(comparison == nil ? "|---|--:|--:|" : "|---|--:|--:|--:|")
        for (name, metric, before) in metrics {
            var row = "| \(name) | \(metric.formattedPercent) % | \(metric.covered)/\(metric.total) |"
            if let before { row += " \(CoverageComparison.change(from: before, to: metric)) |" }
            output.append(row)
        }

        if lineCounting == .llvm { output += ["", "Lines are counted like in `llvm-cov report` and Xcode."] }

        if targetNames.count > 1 {
            output += ["", "| Target | Lines | Functions | Regions |", "|---|--:|--:|--:|"]
            output += targets.map { target in
                let metrics = [target.lines, target.functions, target.regions]
                return "| \(Self.cell(target.name)) | "
                    + metrics.map { Self.percent($0, missing: "") }.joined(separator: " | ") + " |"
            }
        }

        if let comparison, !comparison.changedFiles.isEmpty {
            output += ["", "**Changed files**", "", "| File | Before | Now |", "|---|--:|--:|"]
            output += comparison.changedFiles.map { change in
                "| \(Self.cell(change.path)) | \(Self.percent(change.before, missing: "new")) "
                    + "| \(Self.percent(change.after, missing: "gone")) |"
            }
        }

        output += ["", "<details><summary>All files</summary>", "", "| File | Lines | Not covered |", "|---|--:|---|"]
        output += files.map { file in
            "| \(Self.cell(file.path)) | \(file.lines.formattedPercent) % | \(lineRanges(file.uncoveredLines)) |"
        }
        output += ["", "</details>"]

        if !unmeasuredFiles.isEmpty {
            output += [
                "", "<details><summary>\(unmeasuredFiles.count) files are not in the measurement</summary>", "",
                "No test links them, or nothing in them runs.", ""
            ]
            output += unmeasuredFiles.map { "- `\($0)`" }
            output += ["", "</details>"]
        }
        return output.joined(separator: "\n") + "\n"
    }

    private static func cell(_ path: String) -> String {
        "`\(path.replacing("|", with: "\\|"))`"
    }

    private static func percent(_ metric: CoverageMetric?, missing: String) -> String {
        metric.map { $0.total == 0 ? $0.formattedPercent : "\($0.formattedPercent) %" } ?? missing
    }
}
