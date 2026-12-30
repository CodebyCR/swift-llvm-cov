/// How many of a kind of thing (lines, functions, regions) the tests ran.
///
/// - Since: 0.1.0
public struct CoverageMetric: Codable, Hashable, Sendable {
    /// The number that ran at least once.
    ///
    /// - Since: 0.1.0
    public var covered: Int

    /// The number that could have run.
    ///
    /// - Since: 0.1.0
    public var total: Int

    /// Creates a metric from its two numbers.
    ///
    /// - Since: 0.1.0
    public init(covered: Int, total: Int) {
        self.covered = covered
        self.total = total
    }

    /// Nothing measured.
    ///
    /// - Since: 0.1.0
    public static let zero = Self(covered: 0, total: 0)

    /// The share in percent, or `nil` if there is nothing to run.
    ///
    /// - Since: 0.1.0
    public var percent: Double? {
        total == 0 ? nil : Double(covered) * 100 / Double(total)
    }

    /// The share with one decimal, rounded down: 99.96 % reads `99.9`, so `100` always means everything.
    /// `n/a` if there is nothing to run.
    ///
    /// - Since: 0.1.0
    public var formattedPercent: String {
        guard total > 0 else { return "n/a" }
        guard covered < total else { return "100" }
        let tenths = covered * 1_000 / total
        return "\(tenths / 10).\(tenths % 10)"
    }

    /// Adds up two metrics.
    ///
    /// - Since: 0.1.0
    public static func + (left: Self, right: Self) -> Self {
        Self(covered: left.covered + right.covered, total: left.total + right.total)
    }
}
