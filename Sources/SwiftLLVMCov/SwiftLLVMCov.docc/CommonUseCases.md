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
option. Your package doesn't change. Lines right after a crash in the same block may count as run, because LLVM counts
blocks and not lines.

## Show a badge in the README

![Each push to main updates the badge on a branch of its own.](usecase-badge.svg)

The GitHub Action of this package runs the tests and puts the badge on a branch of its own, so a protected `main`
stays untouched:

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

The README shows the file from there:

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

The exact number is compared, not the rounded one. All reports are written before the command fails.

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

All files below the current folder count; choose with `--ignore-filename-regex`.
