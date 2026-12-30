#!/bin/sh
# Draws the badges that the README shows, into docs/badges. Run it after a change of the badge.

set -eu
cd "$(dirname "$0")/.."

swift build -c release >&2
tool="$(swift build -c release --show-bin-path)/swift-llvm-cov"
report="$(mktemp)"
trap 'rm -f "$report"' EXIT

mkdir -p docs/badges
for percent in 10 30 50 65 72 80 85 90 95 100; do
    counts="{\"covered\":$percent,\"total\":100}"
    printf '{"formatVersion":1,"name":"Example","lines":%s,"functions":%s,"regions":%s,"files":[],"unmeasuredFiles":[]}' \
        "$counts" "$counts" "$counts" >"$report"
    for style in pill flat; do
        "$tool" badge "$report" --badge-style "$style" --minimum 80 --output "docs/badges/$style-$percent.svg"
    done
done
