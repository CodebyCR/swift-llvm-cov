#!/bin/bash
# Provides the program for the action: from the release the workflow refers to, or built from the source of the action.
# Sets the output 'tool'.
set -euo pipefail

repository="${ACTION_REPOSITORY:-CodebyCR/swift-llvm-cov}"
folder="$(mktemp -d "${RUNNER_TEMP:-/tmp}/swift-llvm-cov.XXXXXX")"

version_of_ref() {
    if [[ "$ACTION_REF" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
        echo "$ACTION_REF"
    elif [[ "$ACTION_REF" =~ ^[0-9a-f]{40}$ ]]; then
        # Workflows may pin the commit of a release instead of its tag.
        git ls-remote --tags "https://github.com/$repository.git" \
            | sed -nE "s#^${ACTION_REF}[[:space:]]+refs/tags/([0-9]+\.[0-9]+\.[0-9]+)(\^\{\})?\$#\1#p" | head -n 1
    fi
}

download() {
    local version platform
    version="$(version_of_ref)"
    [ -n "$version" ] || return 1
    case "$(uname -s)-$(uname -m)" in
        Darwin-*) platform=macos-universal ;;
        Linux-x86_64) platform=linux-x86_64 ;;
        Linux-aarch64 | Linux-arm64) platform=linux-aarch64 ;;
        *) return 1 ;;
    esac
    # The Swift images have no curl; there the program is built.
    command -v curl >/dev/null || return 1
    curl --fail --silent --show-error --location --retry 3 \
        "https://github.com/$repository/releases/download/$version/swift-llvm-cov-$platform.tar.gz" \
        | tar -xz -C "$folder" || return 1
    # An older Linux may lack a library the program needs.
    "$folder/swift-llvm-cov" --help >/dev/null 2>&1 || return 1
    echo "Using swift-llvm-cov $version"
}

if download; then
    tool="$folder/swift-llvm-cov"
else
    echo "There is no ready program for this version and system, building it"
    build=(swift build -c release --product swift-llvm-cov --package-path "$GITHUB_ACTION_PATH" --scratch-path "$folder/build")
    "${build[@]}"
    tool="$("${build[@]}" --show-bin-path)/swift-llvm-cov"
fi
echo "tool=$tool" >>"$GITHUB_OUTPUT"
