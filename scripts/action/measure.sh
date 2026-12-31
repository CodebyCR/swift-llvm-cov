#!/bin/bash
# Runs the tests, or reads the data in INPUT, and writes the reports.
# Sets the output 'directory' to the folder with the badge and the numbers.
set -euo pipefail

directory="$(mktemp -d "$RUNNER_TEMP/coverage.XXXXXX")"
echo "directory=$directory" >>"$GITHUB_OUTPUT"

# Adds an option for each line of a text, so values may have spaces: add_lines <text> [<option>]
add_lines() {
    local line
    while IFS= read -r line; do
        if [ -n "$line" ]; then options+=(${2:+"$2"} "$line"); fi
    done <<<"$1"
}

if [ -n "$INPUT" ]; then
    # Better than to ignore them: these only work when the tests run here.
    if [ "$CONTINUOUS_MODE" = true ] || [ -n "$TEST_ARGUMENTS" ]; then
        echo "::error::'continuous-mode' and 'test-arguments' can't be used with 'input', which runs no tests"
        exit 1
    fi
    options=(report)
    add_lines "$INPUT" --input
    add_lines "$PATH_PREFIX_MAP" --path-prefix-map
    add_lines "$TARGET_PATH" --target-path
else
    if [ -n "$PATH_PREFIX_MAP$TARGET_PATH" ]; then
        echo "::error::'path-prefix-map' and 'target-path' need 'input'"
        exit 1
    fi
    options=(test)
fi

options+=(
    --github --package-path "$PACKAGE_PATH"
    --json "$directory/$NAME.json" --badge "$directory/$NAME.svg"
    --badge-label "$BADGE_LABEL" --badge-style "$BADGE_STYLE"
)
if [ -n "$BASELINE" ]; then options+=(--baseline "$BASELINE"); fi
if [ -n "$FAIL_UNDER_LINES" ]; then options+=(--fail-under-lines "$FAIL_UNDER_LINES"); fi
if [ -n "$FAIL_UNDER_FILE_LINES" ]; then options+=(--fail-under-file-lines "$FAIL_UNDER_FILE_LINES"); fi
add_lines "$FAIL_UNDER_TARGET_LINES" --fail-under-target-lines
if [ "$CONTINUOUS_MODE" = true ]; then options+=(--continuous-mode); fi

add_lines "$ARGUMENTS"
options+=(--)
add_lines "$TEST_ARGUMENTS"

"$TOOL" "${options[@]}"
