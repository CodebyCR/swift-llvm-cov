# AGENTS.md: swift-llvm-cov

Guidance for coding agents working in this repository. `README.md` explains the tool for users.

## What this package is

The command `swift llvm-cov` and the library `SwiftLLVMCov` behind it: run the tests of a Swift package, read the
coverage SwiftPM exports, and report it.

| Place | Role |
|---|---|
| `SwiftPackage` | runs `swift test`, asks SwiftPM for the sources and for the path of the data |
| `RawCoverage` | merges and exports the data itself after a failed run, when SwiftPM doesn't |
| `ContinuousMode` | the object file that keeps the counters of a crashing process on disk |
| `Toolchain` | runs `swift` and the LLVM tools that belong to it |
| `LLVMExport` | decodes the JSON of `llvm-cov export`; line counts by the rules of LLVM's `LineCoverageStats` |
| `SourceSelection` | which files count; the initializers of `CoverageReport` that apply it |
| `PathPrefixMap` | finds the files of data that was measured on another computer |
| `TargetPath` | names folders as targets, for data that isn't from a Swift package |
| `CoverageReport` | the measured files; every format is an extension of it in `Formats/` |
| `CoverageSummary` | the JSON report, also the baseline of `CoverageComparison` |
| `CoverageBadge` | the SVG, styles `pill` and `flat`; with `BadgeColors` and `BadgeBackground` (particles) |
| `action.yml`, `scripts/action` | the GitHub Action: installs the program, compares, measures, pushes the badge |
| `Sources/swift-llvm-cov` | options and commands only; logic belongs in the library |

## Hard rules

1. **Only Swift**, scripts for figures included. The only dependency is swift-argument-parser, for the command.
   One exception: the few lines of C in `ContinuousMode` have to run before the tests, inside of them.
2. **Ask SwiftPM, don't search.** The layout of `.build` differs between versions and platforms. Paths come from
   `--show-codecov-path` and `swift package describe`. Only `RawCoverage` knows the names of the test bundles next to
   that path.
3. **Nothing goes missing silently.** Files without data are listed, an empty selection is an error, and a failed
   command is never taken for "no coverage".
4. **One count for lines** within a report: table, badge, JSON and limits use `FileCoverage.lines`, by default each line
   once. LCOV and the marks of the web page are about single lines and always use `lineCounts`.
5. **Standard output belongs to the report.** The output of the tests goes to standard error.
6. **The JSON report is API.** It is the baseline of later runs. An incompatible change raises
   `CoverageSummary.currentFormatVersion`.
7. **The badge is deterministic** and loads nothing from the network. It has to be readable on light and dark ground,
   at rest as well as in motion. GitHub blocks scripts in images; animate with CSS.
8. No `unsafeFlags`, no `@unchecked Sendable`. Compiler settings: `strictSettings` in `Package.swift`.

## The GitHub Action

- Inputs reach the scripts as environment variables, never inside of `run`: they are free text.
- The step that runs the tests gets no token.
- For a released version it downloads the program from the release, otherwise it builds it. `uses: ./` in the CI always
  tests the current source.
- The scripts run with the Bash 3.2 of macOS and in the Swift images, which have neither `curl` nor `jq`.
- `gh` can't list a release in the GitHub Marketplace. The maintainer edits the release in the browser and ticks
  *Publish this Action to the GitHub Marketplace*. Edit the release of the workflow; a release created by hand has no
  programs, as happened with 0.2.1.

## Commands

```sh
swift build
swift test                                 # the suite "Measuring a package" runs the real toolchain, about 30 s
swiftlint lint --strict
shellcheck -x scripts/*.sh scripts/action/*.sh && actionlint
scripts/swift-format.sh lint               # or: format
swift scripts/make_docc_figures.swift      # draws the figures; edit the script, not the SVG files
scripts/make_badge_examples.sh             # draws the badges in the README, after a change of the badge
xcodebuild docbuild -scheme SwiftLLVMCov -destination 'generic/platform=macOS'
git config core.hooksPath .githooks        # once per clone: format staged files on commit
```

## Language

Everything in the repository and on GitHub is written in English: code comments, commit messages, issues, pull
requests, release notes and documentation.

## Documentation

- Every public declaration has a `///` comment whose last line names its version: `/// - Since: 0.1.0`.
- A change of an option, a default or the behavior updates the README, the DocC catalog and the skill
  `adopting-swift-llvm-cov` in the same change.
- The Swift Package Index publishes the documentation of each release (`.spi.yml`):
  <https://swiftpackageindex.com/CodebyCR/swift-llvm-cov/documentation>

## Releasing

`main` only changes through pull requests with a green CI. The version is the git tag, without `v`. Don't create it by
hand: run `gh workflow run release.yml -f bump=<patch|minor|major> -f dry_run=true`, then without `dry_run` after the
maintainer agreed. `major`: incompatible change of options, API or the JSON report; `minor`: something new; `patch`:
fixes and documentation.

After a release, raise the version in the examples of the README, the DocC catalog and the skill.
