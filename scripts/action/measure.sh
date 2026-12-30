#!/bin/bash
# Runs the tests and writes the reports. Sets the output 'directory' to the folder with the badge and the numbers.
set -euo pipefail

directory="$(mktemp -d "$RUNNER_TEMP/coverage.XXXXXX")"
echo "directory=$directory" >>"$GITHUB_OUTPUT"

options=(
    test --github --package-path "$PACKAGE_PATH"
    --json "$directory/$NAME.json" --badge "$directory/$NAME.svg"
    --badge-label "$BADGE_LABEL" --badge-style "$BADGE_STYLE"
)
if [ -n "$BASELINE" ]; then options+=(--baseline "$BASELINE"); fi
if [ -n "$FAIL_UNDER_LINES" ]; then options+=(--fail-under-lines "$FAIL_UNDER_LINES"); fi
if [ "$CONTINUOUS_MODE" = true ]; then options+=(--continuous-mode); fi

# One option per line, so values may have spaces.
while IFS= read -r line; do
    if [ -n "$line" ]; then options+=("$line"); fi
done <<<"$ARGUMENTS"
options+=(--)
while IFS= read -r line; do
    if [ -n "$line" ]; then options+=("$line"); fi
done <<<"$TEST_ARGUMENTS"

"$TOOL" "${options[@]}"
