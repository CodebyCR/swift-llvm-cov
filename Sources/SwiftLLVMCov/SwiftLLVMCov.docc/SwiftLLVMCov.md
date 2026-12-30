# ``SwiftLLVMCov``

Measure the code coverage of a Swift package and turn it into a table, a badge, Markdown, a web page, LCOV or JSON.

## Overview

The package brings the command `swift llvm-cov`, modeled on `cargo llvm-cov`, and this library behind it. One call
runs the tests and reports what they covered:

```sh
swift llvm-cov --badge coverage.svg --markdown coverage.md --fail-under-lines 80
```

![swift test writes the measurement as JSON, swift package describe names the sources of your targets; both meet in
the report, from which the table, the badge, Markdown, the web page, LCOV, JSON and the limits are
made.](architecture.svg)

SwiftPM answers both questions, where the data is and which files are yours. That is what keeps tests, dependencies
and generated code out of the numbers.

### What the numbers mean

- **Lines** count once each. `llvm-cov report` counts the lines of a closure again for the function around it, so
  its line coverage can differ by a point or two. LCOV, the web page and the badge all use the same count.
- **Functions** and **regions** are the numbers of LLVM. A region is a stretch of code that always runs together,
  so regions also show a branch that shares its line with others.
- Percentages are rounded down: `100` always means everything.
- Files without any data are listed as *not in the measurement* and don't count. Either no test links their target,
  or nothing in them runs, as in a file with only a protocol. An untested executable would otherwise go unnoticed.

### Use the library

```swift
import Foundation
import SwiftLLVMCov

let package = SwiftPackage(directory: URL(fileURLWithPath: "."))
try package.test()
let report = try package.report(selection: SourceSelection(ignoredPaths: ["Generated/"]))
print(report.lines.formattedPercent)
try Data(CoverageBadge(report.lines).svg().utf8).write(to: URL(fileURLWithPath: "coverage.svg"))
```

## Topics

### Essentials

- <doc:CommonUseCases>

### Measuring

- ``SwiftPackage``
- ``SourceSelection``
- ``CoverageError``

### The report

- ``CoverageReport``
- ``FileCoverage``
- ``LineCount``
- ``CoverageMetric``

### Using the report

- ``CoverageBadge``
- ``CoverageThresholds``
- ``CoverageSummary``
- ``CoverageComparison``
