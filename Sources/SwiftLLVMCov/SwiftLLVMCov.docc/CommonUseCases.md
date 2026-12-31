# Common use cases

What to call for the usual tasks, on your Mac and in the CI.

## Find what the tests miss

![A source file whose lines are marked as run or not run.](usecase-gaps.svg)

```sh
swift llvm-cov --show-missing-lines
swift llvm-cov report --html coverage.html   # the last run again, as a web page
```

`report` doesn't run the tests again. Arguments for `swift test` follow after `--`:

```sh
swift llvm-cov -- --filter ParserTests
```

If a test fails, the report covers what ran until then, and the command fails after writing it. Only the badge stays as
it was.

## Measure code that crashes

A process that crashes writes no coverage data. That is also true for exit tests, so the check behind a `fatalError`
or `precondition` looks untested although a test proves it:

```swift
@Test func refusesNegativeNumbers() async {
    await #expect(processExitsWith: .failure) { _ = squareRoot(-1) }
}
```

```sh
swift llvm-cov --continuous-mode
```

The counters are then on disk while the tests run and survive a crash, a timeout or a kill. For that, `clang` of the
Swift toolchain compiles a small file that is linked into the tests; on Linux your code is compiled with one more
option. Your package doesn't change.

**Line counts:** the code in crashing processes is added; everything else is measured the same way. Lines right after a
crash in the same block may count as run, because LLVM counts blocks and not lines. Four packages usually had the same
number of covered lines with and without the mode. In two of more than 20 runs with it, one of them was off by one and
by ten of 1545 lines, which couldn't be reproduced. Leave some room below a limit.

**Run time:** on macOS, the same packages took 0.7 to 2.7 seconds longer (three runs each, already built):

| Without | With the mode | |
|--:|--:|--:|
| 1.9 s | 2.6 s | +37 % |
| 12.4 s | 15.1 s | +22 % |
| 16.7 s | 17.6 s | +5 % |
| 29.3 s | 30.6 s | +4 % |

Switching the mode on or off links the tests again. On Linux one of the packages took 1.7 instead of 1.5 seconds. There
the first run with the mode also compiles your code again, because of the additional option.

## Show a badge in the README

![Each push to main updates the badge on a branch of its own.](usecase-badge.svg)

The GitHub Action of this package runs the tests and puts the badge on a branch of its own, so a protected `main`
stays untouched:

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

### Save minutes in a private repository

In public repositories the standard runners are free. In private ones they use up the included usage of your plan, and a
minute on macOS costs [about ten times as much](https://docs.github.com/en/billing/reference/actions-runner-pricing) as
one on Linux. If your package builds on Linux, measure it there:

```yaml
    runs-on: ubuntu-latest
```

Swift is already installed on this runner, and the action downloads its program instead of building it. A container such
as `swift:6.2` is only needed for a certain version of Swift; its image has no `curl`, so the action builds the program in
each run. A package that needs AppKit, SwiftUI or another framework of Apple has to stay on macOS. Code within
`#if canImport(Darwin)` isn't measured on Linux, so the number can differ from the one on your Mac.

### Show the badge

The README shows the file from the branch:

```markdown
![Coverage](https://raw.githubusercontent.com/<owner>/<repo>/badges/coverage.svg)
```

Without the action, `swift llvm-cov --badge coverage.svg --json coverage.json` writes the files, and the CI pushes them.

The badge looks like a label on GitHub, and its border fills up to the coverage. Its color changes without steps: from
red over orange and yellow to green at the required coverage, and from there over cyan to purple at 100 %.
`--fail-under-lines` sets the requirement and marks it on the border in white; without it, 75 % is green. The
command `badge` draws the same from a JSON report, there with `--minimum`.

The default `--badge-style pill` is 24 points high; `flat` is 20 points high and fits next to other badges. Particles
drift behind the text, more of them the better the coverage is, and at 100 % some become stars. GitHub plays the
animation in a README too. Readers who ask their system for less motion see the badge at rest.

## See what a pull request changes

![The report of a pull request is compared with the one of main.](usecase-pullrequest.svg)

The action does this by itself as soon as the branch `badges` exists. The same by hand:

```sh
git fetch origin badges && git show FETCH_HEAD:coverage.json > baseline.json
swift llvm-cov --baseline baseline.json --github
```

`--github` adds the report to the summary of the workflow run and sets the outputs `line-coverage`,
`function-coverage` and `region-coverage` for later steps.

## Fail below a limit

![Below the limit the check fails, but the reports are written.](usecase-limit.svg)

```sh
swift llvm-cov --fail-under-lines 80 --fail-under-file-lines 50
```

The first limit is for the whole package, the second for every single file: it catches one poorly tested file that a good
total would hide. In the action they are the inputs `fail-under-lines` and `fail-under-file-lines`.

The exact number is compared, not the rounded one. All reports are written before the command fails.

## Get the same number as Xcode

```sh
swift llvm-cov --line-counting llvm
```

By default each line of a file counts once. `llvm-cov report` and Xcode count a line again for every closure and function
around it, which weighs nested code such as SwiftUI views more. With `llvm` the table, the badge, the limits and the JSON
use their count; LCOV and the marks in the web page stay the same, as they are about single lines. In the action, put
`--line-counting=llvm` into `arguments`. Choose one way per project: a comparison between the two says little.

## Report on an Xcode project

The command doesn't run Xcode's tests, but it reads their data:

```sh
xcodebuild test -scheme App -destination 'platform=macOS' -enableCodeCoverage YES -derivedDataPath build
xcrun llvm-cov export -format=text build/Build/Products/Debug/App.app/Contents/MacOS/App.debug.dylib \
    -instr-profile="$(ls build/Build/ProfileData/*/Coverage.profdata)" > coverage.json
swift llvm-cov report --input coverage.json --ignore-filename-regex '^build/'
```

In a debug build the code of the app is in `App.debug.dylib`; without this file, use the program next to it. On iOS both
are directly in `App.app`.

If a command line tool or a package belongs to the app, both can be in one report. Name the folders, and each part gets
its own line and, if you like, its own limit:

```sh
swift test --package-path Core --enable-code-coverage
swift llvm-cov report --input coverage.json \
    --input "$(swift test --package-path Core --show-codecov-path)" \
    --target-path App=App --target-path CLI=Core/Sources/cli \
    --fail-under-target-lines App=50 --fail-under-target-lines CLI=90
```

Files outside of the named folders, such as tests, are left out. A name can have several folders. Each file may only be in
one input; if a file is in both, leave it out of the report or export both runs together.

Files that no test touched are listed with 0 %, but there is no check for files without data as with a package.

## Find the target that pulls the total down

A package with several targets gets a line for each of them, above the total and in the Markdown report:

```
Core    █████████████░   93.3 %  14/15
Parser  ░░░░░░░░░░░░░░    0.0 %  0/1
Tool    ░░░░░░░░░░░░░░      n/a  0/0
──────────────────────────────────────
Total   ████████████░░   87.5 %  14/16
```

`n/a` means that none of its files is in the measurement, usually because no test links the target. The JSON report has
the same numbers under `targets`, and each file names its `target`.

### Give each target its own limit

```sh
swift llvm-cov --fail-under-target-lines Core=95 --fail-under-target-lines Tool=60
```

A target that isn't in the measurement misses its limit, and so does a name that doesn't exist: a typo must not look like
a passed check. Targets without a limit are only reported. In the action, `fail-under-target-lines` takes one
`TARGET=PERCENT` per line.

## Leave files out

```sh
swift llvm-cov --target Core --target Parser
swift llvm-cov --ignore-filename-regex '^Sources/App/Generated/' --ignore-filename-regex 'Preview\.swift$'
```

The expression is matched against the path in the package, such as `Sources/Core/A.swift`. Tests, dependencies and
generated code are left out anyway.

## Report on Rust, C or C++

![Rust and Clang write the same JSON, which the report command reads.](usecase-otherlanguages.svg)

```sh
llvm-cov export ./my-tests -instr-profile=tests.profdata > coverage.json
swift llvm-cov report --input coverage.json --badge coverage.svg
```

All files below the current folder count; choose with `--ignore-filename-regex`. The export must not use
`-summary-only`: the report needs to know the lines.

If the data was measured on another computer, say where its folder is here:

```sh
swift llvm-cov report --input coverage.json --path-prefix-map 'D:\a\repo\repo=.'
```

### C++ on Windows with GitHub Actions

swift-llvm-cov runs on macOS and Linux, so one job measures on Windows and another one reports. The Swift toolchain
contains Clang and the LLVM tools, but no C++ standard library; it uses the one of Visual Studio 2022. In the _x64 Native
Tools Command Prompt_:

```bat
clang++ -std=c++23 -O0 -g -fprofile-instr-generate -fcoverage-mapping -fuse-ld=lld tests.cpp -o tests.exe
set LLVM_PROFILE_FILE=tests.profraw
.\tests.exe
llvm-profdata merge -sparse tests.profraw -o tests.profdata
llvm-cov export -format=text tests.exe -instr-profile=tests.profdata -sources src > coverage.json
```

- `-fuse-ld=lld` is needed: with the linker of Visual Studio, `llvm-profdata` rejects the profile (`symbol name is
  empty`).
- `-sources` leaves out the tests.
- Use the runner `windows-2022`. The Visual Studio 2026 of `windows-latest` needs a newer Clang than the one of
  Swift 6.4.

Upload `coverage.json` as an artifact. The second job needs no Swift for a released version of the action:

```yaml
  coverage-report:
    needs: coverage
    runs-on: ubuntu-latest
    permissions:
      contents: write            # only for the badge
    steps:
      - uses: actions/checkout@v7
        with:
          persist-credentials: false
      - uses: actions/download-artifact@v8
        with:
          name: coverage-data
          path: coverage
      - uses: CodebyCR/swift-llvm-cov@0.3.0
        with:
          input: coverage/coverage.json
          path-prefix-map: D:\a\repo\repo=.
          badge: true
```

The folder on the runner is `D:\a\<repository>\<repository>`.
