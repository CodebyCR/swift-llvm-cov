---
name: adopting-swift-llvm-cov
description: Measure and report the code coverage of a Swift package with swift-llvm-cov. Use when adding a coverage badge, a coverage limit or a coverage report to a Swift package or its CI, finding the lines the tests miss, comparing a pull request with main, replacing a script around `swift test --enable-code-coverage`, or when the coverage looks too high, too low or misses files.
---

# Adopting swift-llvm-cov

`swift llvm-cov` runs the tests of a Swift package and reports their coverage. Nothing has to be added to the
`Package.swift`. Common use cases: `Sources/SwiftLLVMCov/SwiftLLVMCov.docc/CommonUseCases.md`.

## Install

Needs Swift 6.2 on macOS 14+ or Linux:

```sh
git clone https://github.com/CodebyCR/swift-llvm-cov.git && cd swift-llvm-cov
swift build -c release && cp "$(swift build -c release --show-bin-path)/swift-llvm-cov" /usr/local/bin/
```

On Linux call it `swift-llvm-cov`: there `swift llvm-cov` only finds programs next to `swift`.

## Look at a package

```sh
swift llvm-cov --show-missing-lines
```

`swift llvm-cov report …` makes further formats from the same run. Only one format can go to standard output (`-`).

## Add it to the CI

On GitHub use the action. It replaces the step that runs `swift test`:

```yaml
jobs:
  test:
    runs-on: macos-latest        # private repository: better ubuntu-latest
    permissions:
      contents: write            # only for the badge
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: CodebyCR/swift-llvm-cov@0.3.0
        with:
          fail-under-lines: 80
          badge: true
```

- **Private repository:** use `runs-on: ubuntu-latest` if the package builds on Linux. Swift is installed there, and a
  minute on macOS uses up about ten times as much of the included usage. Packages that need Apple's frameworks stay on
  macOS. In public repositories both are free.
- Look up the latest release for the version. The inputs are listed in the README.
- `fail-under-file-lines` (since 0.3.0) also fails for a single poorly tested file that the total hides.
- `fail-under-target-lines` (since 0.3.0) gives targets their own limits, one `TARGET=PERCENT` per line, for example a
  high one for the library and a lower one for the app.
- For C++ or Rust, `input` (since 0.3.0) reports the JSON of `llvm-cov export` instead of running tests. If another job
  measured it, `path-prefix-map: OLD=NEW` says where its folder is.
- Without `badge: true`, `contents: read` is enough.
- Set `fail-under-lines` a little below the current value. Never lower it to make a check pass; say so instead.
- The badge appears after the first push to the default branch:
  `https://raw.githubusercontent.com/<owner>/<repo>/badges/coverage.svg`. In a private repository a README can't show it
  from there.
- Several packages in one repository: one step each, with its own `package-path` and `badge-name`.

## Usual mistakes

- **"Not in the measurement"** lists files without data. If one of them holds code, no test links its target: the
  percentage says nothing about it. Tell the user instead of reporting the number alone. A target with `n/a` is the same
  for all of its files.
- **"The coverage data holds no file below …"** after `report --input`: it was measured in another folder; use
  `--path-prefix-map OLD=NEW`.
- **After a failed test** there is a report of what ran, but the command fails and the badge isn't written. Fix the test
  before you judge the numbers.
- **Code behind `fatalError` or `precondition` looks untested** although an exit test covers it: add
  `--continuous-mode`. A crashed process writes no data without it.
- **`--ignore-filename-regex`** matches the path in the package (`Sources/Core/A.swift`), without slashes around the
  expression. Tests, dependencies and generated code are left out anyway.
- **Other options for the build** have to be the same for `report` as for the run before: `-c`, `--scratch-path`.
- **Another number than in Xcode or `llvm-cov report`** is normal: lines in closures count once here, several times
  there. SwiftUI code can differ by five points. `--line-counting llvm` (since 0.3.0) gives their number.
- **Xcode projects** without a `Package.swift`: export the data with `xcrun llvm-cov export` and use `report --input`; see
  "Report on an Xcode project" in the common use cases. Several `--input` with `--target-path NAME=FOLDER` put an app and
  its command line tool in one report.
