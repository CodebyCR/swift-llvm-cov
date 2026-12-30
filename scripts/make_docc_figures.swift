// Draws the figures of the DocC catalog, each in a light and a dark version:
//
//     swift scripts/make_docc_figures.swift
//
// DocC shows the file with `~dark` in dark mode. Edit the drawings here, not the SVG files.

import Foundation

let themes = [
    "": ["ink": "#0b1013", "soft": "#56636b", "accent": "#0a7d5e", "bad": "#c2323f", "fill": "#eef3f5"],
    "~dark": ["ink": "#e8eef1", "soft": "#9aa8b0", "accent": "#2ee6a6", "bad": "#ff7a85", "fill": "#1a2126"]
]

struct Drawing {
    var width: Int
    var height: Int
    var label: String
    var body = ""

    mutating func box(
        _ x: Int,
        _ y: Int,
        _ width: Int,
        _ height: Int,
        _ title: String,
        _ detail: String = "",
        color: String = "ink"
    ) {
        body +=
            #"<rect x="\#(x)" y="\#(y)" width="\#(width)" height="\#(height)" rx="6" fill="{fill}" "#
            + #"stroke="{\#(color)}"/>"#
        let middle = y + height / 2 + 4
        text(x + width / 2, detail.isEmpty ? middle : middle - 7, title, color: color, weight: 600)
        if !detail.isEmpty { text(x + width / 2, middle + 8, detail, color: "soft", size: 10) }
    }

    mutating func text(
        _ x: Int,
        _ y: Int,
        _ text: String,
        color: String = "ink",
        size: Int = 12,
        weight: Int = 400,
        anchor: String = "middle"
    ) {
        let escaped = text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        body +=
            #"<text x="\#(x)" y="\#(y)" text-anchor="\#(anchor)" font-size="\#(size)" font-weight="\#(weight)" "#
            + #"fill="{\#(color)}">\#(escaped)</text>"#
    }

    mutating func arrow(_ path: String, color: String = "soft") {
        body +=
            #"<path d="\#(path)" fill="none" stroke="{\#(color)}" stroke-width="1.4" "#
            + #"marker-end="url(#\#(color))"/>"#
    }

    /// A line of code; `ran` colors the strip in front of it.
    mutating func code(_ x: Int, _ y: Int, width: Int, ran: Bool) {
        body += #"<rect x="\#(x)" y="\#(y)" width="4" height="9" fill="{\#(ran ? "accent" : "bad")}"/>"#
        body +=
            #"<rect x="\#(x + 9)" y="\#(y + 2)" width="\#(width)" height="5" rx="2" fill="{soft}" "#
            + #"fill-opacity=".45"/>"#
    }

    /// The badge of the package, whose border is filled to `percent`.
    mutating func badge(_ x: Int, _ y: Int, _ percent: Int) {
        let border =
            ##"<path d="M\##(x + 1) \##(y + 12)a11 11 0 0 1 11-11h84a11 11 0 0 1 0 22h-84a11 11 0 0 1-11-11z" "##
            + ##"stroke-width="2" pathLength="100" "##
        body +=
            border + ##"fill="#221d38" stroke="#40366b"/>"## + border
            + ##"fill="none" stroke="#9778f4" stroke-dasharray="\##(percent) 100"/><text x="\##(x + 12)" "##
            + ##"y="\##(y + 16)" font-size="12" fill="#e6edf3">coverage</text><text x="\##(x + 70)" "##
            + ##"y="\##(y + 16)" font-size="12" font-weight="700" fill="#bba7f8">\##(percent)%</text>"##
    }

    func svg(_ theme: [String: String]) -> String {
        let markers = theme.keys.sorted().map {
            #"<marker id="\#($0)" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" "#
                + #"orient="auto"><path d="M0 0L10 5L0 10z" fill="{\#($0)}"/></marker>"#
        }
        let svg =
            #"<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 \#(width) \#(height)" width="\#(width * 2)" "#
            + #"height="\#(height * 2)" font-family="-apple-system, BlinkMacSystemFont, Helvetica, Arial, sans-serif" "#
            + #"role="img" aria-label="\#(label)"><title>\#(label)</title><defs>\#(markers.joined())</defs>"#
            + body + "</svg>\n"
        return theme.reduce(svg) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
    }
}

var figures: [String: Drawing] = [:]

var architecture = Drawing(
    width: 640,
    height: 250,
    label: "SwiftPM runs the tests and names the sources; both meet in the report, from which all formats are made"
)
architecture.box(10, 40, 130, 50, "swift test", "runs and measures")
architecture.box(10, 160, 130, 50, "swift package", "describe")
architecture.box(190, 40, 130, 50, "llvm-cov JSON", "every file that ran")
architecture.box(190, 160, 130, 50, "Sources", "of your own targets")
architecture.box(370, 90, 110, 70, "Report", "lines, functions,", color: "accent")
architecture.text(425, 149, "regions", color: "soft", size: 10)
architecture.arrow("M140 65H188")
architecture.arrow("M140 185H188")
architecture.arrow("M320 65C350 65 345 110 368 112")
architecture.arrow("M320 185C350 185 345 140 368 138")
for (index, name) in ["Terminal", "Badge (SVG)", "Markdown", "Web page", "LCOV, JSON", "Limits"].enumerated() {
    let y = 12 + index * 39
    architecture.box(530, y, 100, 28, name, color: index == 1 ? "accent" : "ink")
    architecture.arrow("M480 125C508 125 502 \(y + 14) 528 \(y + 14)", color: index == 1 ? "accent" : "soft")
}
figures["architecture"] = architecture

var gaps = Drawing(
    width: 340,
    height: 130,
    label: "A source file whose lines are marked as run or not run"
)
gaps.box(10, 45, 100, 40, "swift llvm-cov")
gaps.arrow("M110 65H148")
gaps.body += #"<rect x="150" y="14" width="180" height="102" rx="6" fill="{fill}" stroke="{ink}"/>"#
for (index, line) in [(90, true), (120, true), (70, false), (100, false), (40, true), (110, true)].enumerated() {
    gaps.code(164, 26 + index * 14, width: line.0, ran: line.1)
}
gaps.text(322, 61, "missing", color: "bad", size: 10, anchor: "end")
figures["usecase-gaps"] = gaps

var badge = Drawing(
    width: 340,
    height: 130,
    label: "Each push to main updates the badge on a branch of its own"
)
badge.box(10, 14, 74, 30, "main")
badge.arrow("M84 29H112")
badge.box(114, 14, 74, 30, "CI", color: "accent")
badge.arrow("M151 44V72", color: "accent")
badge.box(114, 74, 74, 40, "badges", "branch")
badge.box(10, 74, 74, 40, "README")
badge.arrow("M112 94H86")
badge.badge(206, 80, 98)
figures["usecase-badge"] = badge

var pullRequest = Drawing(
    width: 340,
    height: 130,
    label: "The report of a pull request is compared with the one of main"
)
pullRequest.box(10, 14, 110, 36, "main", "98.0 %")
pullRequest.box(10, 80, 110, 36, "pull request", "96.5 %")
pullRequest.arrow("M120 32C150 32 145 58 168 61")
pullRequest.arrow("M120 98C150 98 145 72 168 69")
pullRequest.box(170, 40, 160, 50, "-1.5 points", "and the files behind it", color: "bad")
figures["usecase-pullrequest"] = pullRequest

var limit = Drawing(
    width: 340,
    height: 130,
    label: "Below the limit the check fails, but the reports are written"
)
limit.body +=
    ##"<rect x="20" y="52" width="300" height="12" rx="6" fill="{soft}" fill-opacity=".25"/>"##
    + ##"<rect x="20" y="52" width="222" height="12" rx="6" fill="{bad}"/>"##
    + ##"<path d="M260 38V78" stroke="{ink}" stroke-width="1.5"/>"##
limit.text(260, 30, "80 % required", size: 11)
limit.text(131, 44, "74 % measured", color: "bad", size: 11)
limit.text(170, 106, "exit code 1, reports are written", color: "soft", size: 11)
figures["usecase-limit"] = limit

var otherLanguages = Drawing(
    width: 340,
    height: 130,
    label: "Rust and Clang write the same JSON, which the report command reads"
)
for (index, name) in ["Rust", "C, C++"].enumerated() {
    otherLanguages.box(10, 18 + index * 56, 70, 36, name)
    let start = 36 + index * 56
    let end = 61 + index * 8
    otherLanguages.arrow("M80 \(start)C98 \(start) 94 \(end) 108 \(end)")
}
otherLanguages.box(110, 42, 90, 46, "llvm-cov", "export")
otherLanguages.arrow("M200 65H222")
otherLanguages.box(224, 42, 106, 46, "report", "--input", color: "accent")
figures["usecase-otherlanguages"] = otherLanguages

let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
    .appendingPathComponent("Sources/SwiftLLVMCov/SwiftLLVMCov.docc/Resources")
for (name, figure) in figures {
    for (suffix, theme) in themes {
        try Data(figure.svg(theme).utf8).write(to: folder.appendingPathComponent("\(name)\(suffix).svg"))
    }
}
