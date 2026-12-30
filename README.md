<h1 align="center">swift-llvm-cov</h1>

<p align="center">
  <a href="https://github.com/CodebyCR/swift-llvm-cov/actions/workflows/ci.yml"><img
    src="https://raw.githubusercontent.com/CodebyCR/swift-llvm-cov/badges/coverage.svg"
    alt="Coverage of this package"></a>
</p>

<p align="center"><em>Code coverage for Swift packages in one command: table, badge, Markdown, web page, LCOV, JSON.</em></p>

```sh
swift llvm-cov
```

```
Sources/Demo/Parser.swift   █████████████░   93.3 %  14/15
Sources/Demo/Writer.swift   ██████████████    100 %  22/22
──────────────────────────────────────────────────────────
Total                       █████████████░   97.2 %  36/37
```

What [`cargo llvm-cov`](https://github.com/taiki-e/cargo-llvm-cov) is for Rust, with the badge and the reports of
[octocov](https://github.com/k1LoW/octocov). Written in Swift, without any service or account.

- **Only your code counts.** Tests, dependencies and generated code are left out without any setup.
- **Nothing goes missing silently.** Files that no test links are named instead of ignored.
- **The badge is a file.** An animated SVG in two styles that you host yourself.
- **Crashes count too.** `--continuous-mode` measures exit tests and processes that crash or are killed.

## Badges

```sh
swift llvm-cov --badge coverage.svg --fail-under-lines 80
```

The border fills up to the coverage. The color changes without steps, from red to green at your limit and on to purple
at 100 %; the white mark is the limit, here 80 %.

| `--badge-style pill` | `--badge-style flat` | |
|---|---|---|
| ![coverage 10 %](docs/badges/pill-10.svg) | ![coverage 10 %](docs/badges/flat-10.svg) | far below the limit |
| ![coverage 30 %](docs/badges/pill-30.svg) | ![coverage 30 %](docs/badges/flat-30.svg) |  |
| ![coverage 50 %](docs/badges/pill-50.svg) | ![coverage 50 %](docs/badges/flat-50.svg) |  |
| ![coverage 65 %](docs/badges/pill-65.svg) | ![coverage 65 %](docs/badges/flat-65.svg) |  |
| ![coverage 72 %](docs/badges/pill-72.svg) | ![coverage 72 %](docs/badges/flat-72.svg) | almost there |
| ![coverage 80 %](docs/badges/pill-80.svg) | ![coverage 80 %](docs/badges/flat-80.svg) | the limit is reached |
| ![coverage 85 %](docs/badges/pill-85.svg) | ![coverage 85 %](docs/badges/flat-85.svg) |  |
| ![coverage 90 %](docs/badges/pill-90.svg) | ![coverage 90 %](docs/badges/flat-90.svg) |  |
| ![coverage 95 %](docs/badges/pill-95.svg) | ![coverage 95 %](docs/badges/flat-95.svg) |  |
| ![coverage 100 %](docs/badges/pill-100.svg) | ![coverage 100 %](docs/badges/flat-100.svg) | everything is covered |

The badge at the top is the one of this package: the CI measures the package with itself after each push to `main` and
puts the result on the branch `badges`. [How to set that
up](Sources/SwiftLLVMCov/SwiftLLVMCov.docc/CommonUseCases.md#show-a-badge-in-the-readme).

## GitHub Action

```yaml
jobs:
  test:
    runs-on: macos-latest        # or Linux with Swift
    permissions:
      contents: write            # only for the badge
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: CodebyCR/swift-llvm-cov@0.2.0
        with:
          fail-under-lines: 80
          badge: true
```

It runs the tests, so it replaces the step with `swift test`. The report is in the summary of the run and shows what a
pull request changes compared with the default branch. After a push there, the badge lands on the branch `badges`:

```markdown
![Coverage](https://raw.githubusercontent.com/<owner>/<repo>/badges/coverage.svg)
```

| Input | Default | |
|---|---|---|
| `fail-under-lines` | | fail below this percentage, and mark it on the badge |
| `badge` | `false` | update the badge after a push to the default branch |
| `continuous-mode` | `false` | measure exit tests and crashes as well |
| `package-path` | `.` | the folder of the package |
| `arguments` | | more [options](#usage), one per line, such as `--lcov=coverage.lcov` |
| `test-arguments` | | options for `swift test`, one per line |
| `badge-style`, `badge-label` | `pill`, `coverage` | the look of the badge |
| `badge-branch`, `badge-name` | `badges`, `coverage` | where it goes; use a name for each package of a repository |
| `token` | `github.token` | reads and writes the badge branch |

The outputs `line-coverage`, `function-coverage` and `region-coverage` are for later steps.

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Sources/SwiftLLVMCov/SwiftLLVMCov.docc/Resources/architecture~dark.svg">
  <img src="Sources/SwiftLLVMCov/SwiftLLVMCov.docc/Resources/architecture.svg" alt="swift test and swift package describe feed the report, from which all formats are made">
</picture>

## Installation

Needs Swift 6.2 on macOS 14 or later, or on Linux. The [latest
release](https://github.com/CodebyCR/swift-llvm-cov/releases/latest) has the program for both. Or build it:

```sh
git clone https://github.com/CodebyCR/swift-llvm-cov.git
cd swift-llvm-cov
swift build -c release
cp "$(swift build -c release --show-bin-path)/swift-llvm-cov" /usr/local/bin/
```

On macOS `swift llvm-cov` works with any folder in your `PATH`. On Linux, `swift` looks for subcommands only next to
itself: copy the program there, or call it as `swift-llvm-cov`.

## Usage

```sh
swift llvm-cov --show-missing-lines                    # which lines never ran
swift llvm-cov --badge coverage.svg --json report.json # several formats in one run
swift llvm-cov --baseline report.json --markdown -     # what changed since then
swift llvm-cov --fail-under-lines 80                   # exit code 1 below 80 %
swift llvm-cov --continuous-mode                       # include exit tests and crashes
swift llvm-cov report --html coverage.html             # the last run again, without testing
swift llvm-cov -- --filter ParserTests                 # arguments for swift test
```

`swift llvm-cov help test` lists all options.

It reads the JSON of any `llvm-cov export`, so a Rust or C++ project gets the same reports with
`swift llvm-cov report --input coverage.json`.

## Limits

- Swift packages only; the result bundles of Xcode projects are not read.
- Code that the tests start as a separate program is not measured.

## Documentation

[Documentation on the Swift Package Index](https://swiftpackageindex.com/CodebyCR/swift-llvm-cov/documentation), with
[common use cases](Sources/SwiftLLVMCov/SwiftLLVMCov.docc/CommonUseCases.md) and the library `SwiftLLVMCov`.

Coding agents: the skill [`adopting-swift-llvm-cov`](.claude/skills/adopting-swift-llvm-cov/SKILL.md) covers adding
coverage to a package.

## Releasing

The version is the git tag. When `main` is green, run the workflow **Release** and choose `patch`, `minor` or `major`:

```sh
gh workflow run release.yml -f bump=minor -f dry_run=true   # only shows the next version
```

## License

[MIT](LICENSE)
