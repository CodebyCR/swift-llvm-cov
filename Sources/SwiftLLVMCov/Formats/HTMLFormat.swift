public import Foundation

extension CoverageReport {
    /// The report as one web page with the sources, each line marked as run or not. It loads nothing from the
    /// network.
    ///
    /// - Parameter directory: The folder the paths of the files are relative to.
    /// - Throws: If a source file can't be read.
    /// - Since: 0.1.0
    public func html(sourcesIn directory: URL) throws -> String {
        let sections = try files.map { file in
            let source = try String(contentsOf: directory.appending(path: file.path), encoding: .utf8)
            return Self.section(file, source: source)
        }
        let badges = [("lines", lines), ("functions", functions), ("regions", regions)]
            .map { CoverageBadge($0.1, label: $0.0).imageElement }
            .joined(separator: " ")
        var unmeasured = ""
        if !unmeasuredFiles.isEmpty {
            let items = unmeasuredFiles.map { "<li><code>\($0.xmlEscaped)</code></li>" }.joined()
            unmeasured =
                "<h2>Not in the measurement</h2><p>No test links them, or nothing in them runs.</p>"
                + "<ul>\(items)</ul>"
        }
        return """
            <!DOCTYPE html>
            <html lang="en"><head><meta charset="utf-8">
            <meta name="viewport" content="width=device-width,initial-scale=1">
            <title>Coverage of \(name.xmlEscaped)</title><style>\(Self.style)</style></head><body>
            <h1>\(name.xmlEscaped)</h1>
            <p>\(badges)</p>
            \(sections.joined(separator: "\n"))
            \(unmeasured)
            </body></html>

            """
    }

    private static func section(_ file: FileCoverage, source: String) -> String {
        let counts = Dictionary(file.lineCounts.map { ($0.line, $0.hits) }) { first, _ in first }
        var lines = source.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
        if lines.last?.isEmpty == true { lines.removeLast() }
        let rows = lines.enumerated().map { index, text in
            let count = counts[index + 1]
            let kind = count.map { $0 > 0 ? " class=\"hit\"" : " class=\"miss\"" } ?? ""
            return "<tr\(kind)><td>\(index + 1)</td><td>\(count.map(String.init) ?? "")</td>"
                + "<td>\(String(text).xmlEscaped)</td></tr>"
        }
        let percent = file.lines.percent ?? 0
        return """
            <details><summary><code>\(file.path.xmlEscaped)</code>\
            <meter min="0" max="100" low="60" high="90" optimum="100" value="\(percent)"></meter>\
            <b>\(file.lines.formattedPercent) %</b></summary><div><table>\(rows.joined())</table></div></details>
            """
    }

    private static let style = """
        :root{color-scheme:light dark;--hit:light-dark(#dcfbe9,#0e3526);--miss:light-dark(#ffe1e4,#4a1720);\
        --line:light-dark(#d8dee6,#30363d);--soft:light-dark(#5b6570,#9aa4af)}
        body{font:15px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Helvetica,Arial,sans-serif;\
        max-width:1100px;margin:2rem auto;padding:0 1rem}
        details{border:1px solid var(--line);border-radius:8px;margin:.5rem 0;overflow:hidden}
        summary{display:flex;gap:1rem;align-items:center;padding:.5rem .8rem;cursor:pointer}
        summary code{flex:1;overflow-wrap:anywhere}summary b{width:4.5rem;text-align:right}
        div{overflow-x:auto;border-top:1px solid var(--line)}
        table{border-collapse:collapse;width:100%;font:12px/1.55 ui-monospace,Menlo,Consolas,monospace;tab-size:4}
        td{white-space:pre;padding:0 .7rem}td:not(:last-child){text-align:right;color:var(--soft);user-select:none}
        td:last-child{width:100%}.hit{background:var(--hit)}.miss{background:var(--miss)}
        """
}

extension CoverageBadge {
    /// The badge as an image inside the page. Not as inline SVG: the ids of several badges would collide.
    fileprivate var imageElement: String {
        let data = Data(svg().utf8).base64EncodedString()
        let text = "\(label): \(metric.formattedPercent) %".xmlEscaped
        return "<img alt=\"\(text)\" src=\"data:image/svg+xml;base64,\(data)\">"
    }
}
