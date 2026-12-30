/// A badge for the README, drawn as an SVG without any service.
///
/// It looks like a label on GitHub, and its border is the diagram: from the left end clockwise, the bright part is
/// the coverage. The whole badge has one color, which changes without steps with the coverage: from red over orange and
/// yellow to green at the ``minimum``, or at 75 % without one, and from there over cyan to purple at 100 %.
///
/// It is animated, also in a README on GitHub: particles drift behind the text, more of them the better the
/// coverage is, and stars join them at 100 %. Readers who ask their system for less motion see it at rest.
///
/// - Since: 0.1.0
public struct CoverageBadge: Hashable, Sendable {
    /// What the badge looks like.
    ///
    /// - Since: 0.1.0
    public enum Style: String, CaseIterable, Sendable {
        /// 24 points high with round ends, like a label on GitHub.
        ///
        /// - Since: 0.1.0
        case pill
        /// 20 points high with small corners, to stand next to the usual badges.
        ///
        /// - Since: 0.1.0
        case flat
    }

    /// The coverage to show.
    ///
    /// - Since: 0.1.0
    public var metric: CoverageMetric
    /// The text before the number.
    ///
    /// - Since: 0.1.0
    public var label: String
    /// What the badge looks like.
    ///
    /// - Since: 0.1.0
    public var style: Style
    /// The coverage that is required, in percent; it is marked on the border.
    ///
    /// - Since: 0.1.0
    public var minimum: Double?

    /// Creates a badge.
    ///
    /// - Since: 0.1.0
    public init(
        _ metric: CoverageMetric,
        label: String = "coverage",
        style: Style = .pill,
        minimum: Double? = nil
    ) {
        self.metric = metric
        self.label = label
        self.style = style
        self.minimum = minimum
    }

    /// The badge as an SVG document. The same input always gives the same text.
    ///
    /// - Since: 0.1.0
    public func svg() -> String {
        let value = metric.total == 0 ? "n/a" : "\(metric.formattedPercent)%"
        let layout = style == .pill ? Layout.pill : Layout.flat
        // Badges are images: the width can't adapt to the font of the reader, so it is set for both texts.
        let labelWidth = Self.width(of: label, size: layout.fontSize)
        let valueWidth = Self.width(of: value, size: layout.fontSize, bold: true)
        let valueX = layout.padding + labelWidth + 6
        let width = (valueX + valueWidth + layout.padding).rounded(.up)
        let size = "width=\"\(formatted(width))\" height=\"\(formatted(layout.height))\""
        let title = "\(label): \(value)".xmlEscaped
        let colors = BadgeColors(percent: metric.percent, minimum: minimum)
        let background = BadgeBackground(
            width: width,
            height: layout.height,
            colors: colors,
            isComplete: metric.total > 0 && metric.covered == metric.total,
            number: valueX...(valueX + valueWidth)
        )

        return """
            <svg xmlns="http://www.w3.org/2000/svg" \(size) \
            viewBox="0 0 \(formatted(width)) \(formatted(layout.height))" role="img" aria-label="\(title)">
            <title>\(title)</title>
            <defs>
            <clipPath id="shape"><rect \(size) rx="\(formatted(layout.radius))"/></clipPath>
            <path id="border" d="\(border(width: width, layout: layout))" fill="none" pathLength="100"/>
            \(background.definitions)
            </defs>
            <style>
            text{font-family:-apple-system,BlinkMacSystemFont,"Segoe UI","Noto Sans",Helvetica,Arial,sans-serif;\
            font-size:\(formatted(layout.fontSize))px}
            \(borderCSS)
            \(BadgeBackground.css)
            @media (prefers-reduced-motion:reduce){*{animation:none!important}.comet{opacity:0}}
            </style>
            <g clip-path="url(#shape)">
            <rect \(size) fill="#0d1117"/>
            <rect \(size) fill="\(colors.main.hex)" fill-opacity=".15"/>
            \(background.svg)
            \(borderLines(colors))
            </g>
            <text x="\(formatted(layout.padding))" y="\(formatted(layout.baseline))" \
            textLength="\(formatted(labelWidth))" fill="#e6edf3" font-weight="500">\(label.xmlEscaped)</text>
            <text x="\(formatted(valueX))" y="\(formatted(layout.baseline))" \
            textLength="\(formatted(valueWidth))" fill="\(colors.text.hex)" font-weight="700">\(value)</text>
            </svg>

            """
    }

    /// The outline, clockwise from the middle of the left side.
    private func border(width: Double, layout: Layout) -> String {
        let inset = 1.0
        let radius = layout.radius - inset
        let arc = "A\(formatted(radius)) \(formatted(radius)) 0 0 1"
        let (left, right) = (inset, width - inset)
        let (top, bottom) = (inset, layout.height - inset)
        func point(_ x: Double, _ y: Double) -> String { "\(formatted(x)) \(formatted(y))" }
        return """
            M\(point(left, layout.height / 2))V\(formatted(top + radius))\(arc) \(point(left + radius, top))\
            H\(formatted(right - radius))\(arc) \(point(right, top + radius))V\(formatted(bottom - radius))\
            \(arc) \(point(right - radius, bottom))H\(formatted(left + radius))\(arc) \
            \(point(left, bottom - radius))Z
            """
    }

    private var borderCSS: String {
        let percent = formatted(metric.percent ?? 0)
        return """
            .fill{animation:fill 1.4s cubic-bezier(.2,.8,.2,1)}
            .comet{animation:comet 4.5s ease-in-out 1.4s infinite both}
            .tip{animation:pulse 1.8s ease-in-out 1.2s infinite alternate backwards}
            @keyframes fill{from{stroke-dasharray:0 100}}
            @keyframes comet{0%{stroke-dashoffset:0;opacity:0}15%,55%{opacity:.8}\
            70%,to{stroke-dashoffset:-\(percent);opacity:0}}
            @keyframes pulse{from{opacity:.15}to{opacity:1}}
            """
    }

    /// The parts of the border are dashes of the same path, so none of them needs a position of its own.
    private func borderLines(_ colors: BadgeColors) -> String {
        func line(_ attributes: String) -> String { "<use href=\"#border\" \(attributes)/>" }
        var parts = [line("stroke=\"\(colors.main.hex)\" stroke-opacity=\".26\" stroke-width=\"2\"")]
        // Without any coverage there is no line, because even an empty one would have a round end.
        if let percent = metric.percent, percent > 0 {
            let filled = "stroke-width=\"2\" stroke-dasharray=\"\(formatted(percent)) 100\""
            parts.append(line("class=\"fill\" stroke=\"\(colors.main.hex)\" \(filled)"))
            let light = "stroke-width=\"1.4\" stroke-linecap=\"round\" stroke-dasharray=\"2.5 100\" opacity=\"0\""
            parts.append(line("class=\"comet\" stroke=\"#fff\" \(light)"))
            // A closed border has no end that could shine.
            if percent < 100 {
                let end =
                    "stroke-linecap=\"round\" stroke-dasharray=\".01 100\" stroke-dashoffset=\"-\(formatted(percent))\""
                parts.append(line("stroke=\"\(colors.main.hex)\" stroke-opacity=\".35\" stroke-width=\"6\" \(end)"))
                parts.append(line("class=\"tip\" stroke=\"#fff\" stroke-width=\"2.4\" \(end)"))
            }
        }
        if let minimum {
            let start = formatted(-min(max(minimum - 0.4, 0), 99))
            let mark = "stroke-width=\"5\" stroke-dasharray=\"0.8 100\" stroke-dashoffset=\"\(start)\""
            parts.append(line("class=\"minimum\" stroke=\"#fff\" \(mark)"))
        }
        return parts.joined(separator: "\n")
    }

    private struct Layout {
        var height: Double
        var radius: Double
        var padding: Double
        var baseline: Double
        var fontSize: Double

        static let pill = Self(height: 24, radius: 12, padding: 11, baseline: 16.3, fontSize: 12)
        static let flat = Self(height: 20, radius: 5, padding: 8, baseline: 13.9, fontSize: 11)
    }

    /// The width of a text in Helvetica, close enough for all system fonts.
    private static func width(of text: String, size: Double, bold: Bool = false) -> Double {
        let units = text.reduce(0.0) { sum, character in
            switch character {
            case "i", "j", "l", "I", ".", ",", ":", "'", "|", " ": sum + 0.28
            case "f", "t", "r", "(", ")", "-", "/": sum + 0.34
            case "m", "M", "W", "%", "@": sum + 0.87
            case "w": sum + 0.7
            case _ where character.isUppercase: sum + 0.7
            case _ where character.isASCII: sum + 0.55
            default: sum + 1
            }
        }
        return (units * size * (bold ? 1.06 : 1) * 10).rounded() / 10
    }
}

/// A number with at most two decimals and without `.0`.
func formatted(_ value: Double) -> String {
    let rounded = (value * 100).rounded() / 100
    return rounded == rounded.rounded() ? "\(Int(rounded))" : "\(rounded)"
}

extension String {
    /// The text for use in XML and HTML, in attributes as well.
    var xmlEscaped: String {
        replacing("&", with: "&amp;").replacing("<", with: "&lt;").replacing(">", with: "&gt;")
            .replacing("\"", with: "&quot;")
    }
}
