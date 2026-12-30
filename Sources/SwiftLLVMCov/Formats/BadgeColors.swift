import Foundation

/// The color of a badge: one for the border, the particles, the ground and the number. It changes without steps from
/// red over orange and yellow to green at the required coverage, and from there over cyan to GitHub's purple at 100 %.
struct BadgeColors {
    struct Color: Hashable {
        var red: Double
        var green: Double
        var blue: Double

        init(_ hex: Int) {
            red = Double(hex >> 16 & 0xFF)
            green = Double(hex >> 8 & 0xFF)
            blue = Double(hex & 0xFF)
        }

        func mixed(with other: Self, _ share: Double) -> Self {
            var result = self
            result.red += (other.red - red) * share
            result.green += (other.green - green) * share
            result.blue += (other.blue - blue) * share
            return result
        }

        var hex: String {
            "#"
                + [red, green, blue].map { value in
                    let digits = String(Int(value.rounded()), radix: 16)
                    return digits.count == 1 ? "0" + digits : digits
                }
                .joined()
        }
    }

    private struct Stop {
        var place: Double
        var color: Color
    }

    /// From 0 without coverage over 1 at the limit to 2 at 100 %.
    private static let scale = [
        Stop(place: 0, color: Color(0xF85149)), Stop(place: 0.5, color: Color(0xF0883E)),
        Stop(place: 0.8, color: Color(0xE3B341)), Stop(place: 1, color: Color(0x3FB950)),
        Stop(place: 1.5, color: Color(0x2BC8DC)), Stop(place: 2, color: Color(0xA371F7))
    ]

    /// Where the badge is green if no limit is set.
    static let defaultLimit = 75.0

    var percent: Double?
    var limit: Double

    init(percent: Double?, minimum: Double?) {
        self.percent = percent
        limit = min(max(minimum ?? Self.defaultLimit, 0), 100)
    }

    var main: Color {
        guard let percent else { return Color(0x6E7681) }
        let place =
            if percent >= 100 {
                2.0
            } else if percent < limit {
                percent / limit
            } else {
                1 + (percent - limit) / (100 - limit)
            }
        guard let next = Self.scale.firstIndex(where: { $0.place >= place }), next > 0 else {
            return Self.scale[0].color
        }
        let (from, to) = (Self.scale[next - 1], Self.scale[next])
        return from.color.mixed(with: to.color, (place - from.place) / (to.place - from.place))
    }

    /// The same for the number, light enough to read.
    var text: Color { main.mixed(with: Color(0xFFFFFF), 0.35) }
}
