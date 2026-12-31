import Foundation

@testable import SwiftLLVMCov

/// The export of a small package at `/work/Demo`: two targets, their tests, generated code and a dependency.
enum Fixtures {
    static let package = PackageDescription(
        name: "Demo",
        path: "/work/Demo",
        targets: [
            .init(name: "Demo", type: "library", path: "Sources/Demo", sources: ["Demo.swift", "Protocol.swift"]),
            .init(name: "Tool", type: "executable", path: "Sources/Tool", sources: ["main.swift"]),
            .init(name: "Second", type: "library", path: "Sources/Second", sources: ["Second.swift"]),
            .init(name: "DemoTests", type: "test", path: "Tests/DemoTests", sources: ["DemoTests.swift"])
        ]
    )

    /// The segments Swift 6.4 wrote for the file below. The closure in line 6 to 8 lies within `b`, so
    /// `llvm-cov report` counts its three lines twice.
    ///
    ///      1  public func a() -> Int { 1 }
    ///      2  public func b(_ x: Int) -> Int {
    ///      3      if x > 3 {
    ///      4          return 4
    ///      5      }
    ///      6      let y = [1, 2].map { value in
    ///      7          value + x
    ///      8      }
    ///      9
    ///     10      // comment
    ///     11      return y.count
    ///     12  }
    ///     13  public func onlySecond() -> Int {
    ///     14      2
    ///     15  }
    static let demoSegments = """
        [1,24,1,true,true,false],[1,29,0,false,false,false],[2,32,1,true,true,false],[3,8,1,true,true,false],
        [3,13,1,true,false,false],[3,14,0,true,true,false],[5,6,1,true,true,false],[6,24,2,true,true,false],
        [8,6,1,true,false,false],[12,2,0,false,false,false],[13,33,1,true,true,false],[15,2,0,false,false,false]
        """

    static let export = Data(
        """
        {"type":"llvm.coverage.json.export","version":"3.0.1","data":[{"files":[
        \(file("/work/Demo/Sources/Demo/Demo.swift", demoSegments, (4, 4), (6, 7), lines: (17, 18))),
        \(file("/work/Demo/Sources/Second/Second.swift", "[2,26,0,true,true,false],[2,40,0,false,false,false]")),
        \(file("/work/Demo/Tests/DemoTests/DemoTests.swift", "[3,1,1,true,true,false],[3,9,0,false,false,false]")),
        \(file("/work/Demo/.build/out/test_entry_point.swift", "[1,1,1,true,true,false],[9,9,0,false,false,false]")),
        \(file("/work/DemoOther/Sources/Demo/Demo.swift", "[1,1,0,true,true,false],[9,9,0,false,false,false]"))
        ],"functions":[],"totals":{}}]}
        """
        .utf8
    )

    static func report(_ selection: SourceSelection = SourceSelection()) throws -> CoverageReport {
        try CoverageReport(export: LLVMExport.decode(export), package: package, selection: selection)
    }

    private static func file(
        _ path: String,
        _ segments: String,
        _ functions: (Int, Int) = (0, 1),
        _ regions: (Int, Int) = (0, 1),
        lines: (Int, Int) = (0, 1)
    ) -> String {
        """
        {"filename":"\(path)","segments":[\(segments)],"summary":{
        "lines":{"count":\(lines.1),"covered":\(lines.0),"percent":0},
        "functions":{"count":\(functions.1),"covered":\(functions.0),"percent":0},
        "regions":{"count":\(regions.1),"covered":\(regions.0),"notcovered":0,"percent":0}}}
        """
    }
}
