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

1. In a job on macOS or Linux: `swift-llvm-cov --github --badge badges/coverage.svg --json badges/coverage.json`.
2. On a push to `main`, push the folder to a branch `badges`. Don't commit the badge to `main`.
3. In a pull request, fetch `coverage.json` from that branch and add `--baseline`.
4. Add `--fail-under-lines` a little below the current value. Never lower it to make a check pass; say so instead.

Copy the jobs `coverage` and `badge` from `.github/workflows/ci.yml` of this repository.

## Usual mistakes

- **"Not in the measurement"** lists files without data. If one of them holds code, no test links its target: the
  percentage says nothing about it. Tell the user instead of reporting the number alone.
- **After a failed test** there is a report of what ran, but the command fails and the badge isn't written. Fix the test
  before you judge the numbers.
- **Code behind `fatalError` or `precondition` looks untested** although an exit test covers it: add
  `--continuous-mode`. A crashed process writes no data without it.
- **`--ignore-filename-regex`** matches the path in the package (`Sources/Core/A.swift`), without slashes around the
  expression. Tests, dependencies and generated code are left out anyway.
- **Other options for the build** have to be the same for `report` as for the run before: `-c`, `--scratch-path`.
- **A point of difference to `llvm-cov report`** is normal: lines in closures count once here, twice there.
- Xcode projects without a `Package.swift` are not supported.
