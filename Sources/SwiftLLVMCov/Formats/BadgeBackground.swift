import Foundation

/// The moving ground of a badge: a glow and particles in the color of the badge.
///
/// GitHub shows the badge as an image, in which CSS animations run but scripts don't. Everything also has a
/// resting state, for viewers without animations.
struct BadgeBackground {
    var width: Double
    var height: Double
    var colors: BadgeColors
    /// All code is covered: some particles become stars.
    var isComplete: Bool
    /// Where the number stands. A bright dot could be read as a part of it, so particles are faint there.
    var number: ClosedRange<Double>

    /// More coverage, more particles.
    private var particleCount: Int {
        guard let percent = colors.percent else { return 0 }
        let density = isComplete ? 0.32 : 0.06 + 0.2 * percent / 100
        return Int((width * density).rounded())
    }

    static let css = """
        .p{animation:drift 5s linear infinite}
        .s{animation:drift 5s linear infinite,twinkle 1.6s ease-in-out infinite alternate}
        .glow{animation:sway 9s ease-in-out infinite alternate}
        @keyframes drift{0%{transform:translate(-7px,5px);opacity:0}25%,65%{opacity:var(--o)}\
        100%{transform:translate(12px,-9px);opacity:0}}
        @keyframes twinkle{from{fill-opacity:.35}to{fill-opacity:1}}
        @keyframes sway{to{transform:translateX(var(--w))}}
        """

    var definitions: String {
        return """
            <radialGradient id="glowA"><stop stop-color="\(colors.main.hex)" stop-opacity=".5"/>\
            <stop offset="1" stop-color="\(colors.main.hex)" stop-opacity="0"/></radialGradient>
            <radialGradient id="glowB"><stop stop-color="\(colors.main.hex)" stop-opacity=".34"/>\
            <stop offset="1" stop-color="\(colors.main.hex)" stop-opacity="0"/></radialGradient>
            """
    }

    var svg: String {
        guard colors.percent != nil else { return "" }
        let glowRadius = "rx=\"\(formatted(width * 0.38))\" ry=\"\(formatted(height * 0.95))\""
        let glows = """
            <ellipse class="glow" style="--w:\(formatted(width * 0.3))px" cx="\(formatted(width * 0.1))" \
            cy="\(formatted(height))" \(glowRadius) fill="url(#glowA)"/>
            <ellipse class="glow" style="--w:\(formatted(width * -0.35))px" cx="\(formatted(width * 0.9))" cy="0" \
            \(glowRadius) fill="url(#glowB)"/>
            """
        return ([glows] + (0..<particleCount).map(particle)).joined(separator: "\n")
    }

    /// The places come from the golden ratio, not from chance: they are spread evenly, and the same coverage always
    /// gives the same file.
    private func particle(_ index: Int) -> String {
        func spread(_ factor: Double) -> Double {
            (Double(index + 1) * factor).truncatingRemainder(dividingBy: 1)
        }
        let duration = 3.5 + 4 * spread(0.7549)
        let horizontal = width * spread(0.618034)
        // Particles drift up to 12 points to the right.
        let isBehindNumber = horizontal + 13 > number.lowerBound && horizontal - 8 < number.upperBound
        let opacity = formatted((0.45 + 0.5 * spread(0.5698)) * (isBehindNumber ? 0.4 : 1))
        let place = (x: formatted(horizontal), y: formatted(3 + (height - 5) * spread(0.4142)))
        let color = index.isMultiple(of: 3) ? colors.text.hex : colors.main.hex
        let style = """
            style="--o:\(opacity);animation-duration:\(formatted(duration))s;\
            animation-delay:-\(formatted(duration * spread(0.3247)))s" opacity="\(opacity)" fill="\(color)"
            """
        if isComplete, index.isMultiple(of: 3) {
            let star = "m0-3q.4 2.6 3 3q-2.6.4-3 3q-.4-2.6-3-3q2.6-.4 3-3z"
            return "<path class=\"s\" \(style) d=\"M\(place.x) \(place.y)\(star)\"/>"
        }
        let radius = formatted(0.5 + 0.7 * spread(0.2360))
        return "<circle class=\"p\" \(style) cx=\"\(place.x)\" cy=\"\(place.y)\" r=\"\(radius)\"/>"
    }
}
