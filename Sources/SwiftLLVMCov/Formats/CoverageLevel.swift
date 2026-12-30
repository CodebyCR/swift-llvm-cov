/// How good a coverage is, for the colors of the terminal and the web page.
enum CoverageLevel: CaseIterable {
    case none, poor, low, fair, good, excellent

    init(_ metric: CoverageMetric) {
        switch metric.percent {
        case nil: self = .none
        case .some(..<40): self = .poor
        case .some(..<60): self = .low
        case .some(..<75): self = .fair
        case .some(..<90): self = .good
        default: self = .excellent
        }
    }

    var ansiColor: Int {
        switch self {
        case .none: 37
        case .poor: 31
        case .low, .fair: 33
        case .good, .excellent: 32
        }
    }
}
