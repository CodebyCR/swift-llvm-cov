import Foundation

/// The JSON of `llvm-cov export -format=text`, which `swift test --enable-code-coverage` writes, too.
/// Only the parts a report needs.
struct LLVMExport: Decodable {
    struct Unit: Decodable {
        var files: [File]
    }

    struct File: Decodable {
        var filename: String
        var segments: [Segment]
        var summary: Summary
    }

    struct Count: Decodable {
        var count: Int
        var covered: Int

        var metric: CoverageMetric { CoverageMetric(covered: covered, total: count) }
    }

    struct Summary: Decodable {
        /// Missing in the exports of some tools; then lines can only be counted once.
        var lines: Count?
        var functions: Count
        var regions: Count
    }

    /// A point in the file from which on another count holds: `[line, column, count, hasCount, isEntry, isGap]`.
    struct Segment: Decodable {
        var line: Int
        var count: Int
        /// `false` for code that is not measured, for example between two functions.
        var hasCount: Bool
        var isRegionEntry: Bool
        /// A gap is the white space between two regions.
        var isGap: Bool

        init(line: Int, count: Int, hasCount: Bool, isRegionEntry: Bool, isGap: Bool = false) {
            self.line = line
            self.count = count
            self.hasCount = hasCount
            self.isRegionEntry = isRegionEntry
            self.isGap = isGap
        }

        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            line = try container.decode(Int.self)
            _ = try container.decode(Int.self)
            count = try container.decode(Int.self)
            hasCount = try container.decode(Bool.self)
            isRegionEntry = try container.decode(Bool.self)
            isGap = try container.isAtEnd ? false : container.decode(Bool.self)
        }

        fileprivate var startsRegion: Bool { hasCount && isRegionEntry && !isGap }
    }

    var type: String
    var data: [Unit]

    static func decode(_ json: Data) throws -> Self {
        let export = try JSONDecoder().decode(Self.self, from: json)
        guard export.type == "llvm.coverage.json.export" else { throw CoverageError.notAnLLVMExport(type: export.type) }
        return export
    }
}

extension LLVMExport.File {
    /// How often each line with code ran, by the rules of `llvm-cov show` (`LineCoverageStats` in LLVM): the
    /// highest count of the regions that start in the line and of the one that reaches into it.
    var lineCounts: [LineCount] {
        guard let first = segments.first?.line, let last = segments.last?.line else { return [] }
        var result: [LineCount] = []
        var next = segments.startIndex
        var wrapped: LLVMExport.Segment?
        for line in first...max(first, last) {
            let start = next
            while next < segments.endIndex, segments[next].line == line { next += 1 }
            let inLine = segments[start..<next]
            let starting = inLine.filter(\.startsRegion)
            let skipped = inLine.first.map { !$0.hasCount && $0.isRegionEntry } ?? false
            if !skipped, wrapped?.hasCount == true || !starting.isEmpty {
                let reaching = wrapped.map { $0.hasCount ? $0.count : 0 } ?? 0
                result.append(LineCount(line: line, hits: max(reaching, starting.map(\.count).max() ?? 0)))
            }
            wrapped = inLine.last ?? wrapped
        }
        return result
    }
}
