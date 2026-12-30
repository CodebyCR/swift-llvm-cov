#!/bin/bash
# Pushes the badge and the numbers to the badge branch. Other files on it stay, so several packages can share it.
set -euo pipefail

if [ ! -f "$DIRECTORY/$NAME.svg" ]; then
    echo "The tests failed, so the badge stays as it is"
    exit 0
fi
if [ "$BRANCH" = "$DEFAULT_BRANCH" ]; then
    echo "::error::The badge needs a branch of its own, not '$BRANCH'"
    exit 1
fi
# shellcheck source=scripts/action/git_auth.sh
. "$(dirname "$0")/git_auth.sh"

# Another job may push at the same time: then start again from its state.
for attempt in 1 2 3; do
    folder="$(mktemp -d "$RUNNER_TEMP/badge.XXXXXX")"
    if [ -n "$(git ls-remote --heads "$remote" "refs/heads/$BRANCH")" ]; then
        git clone --quiet --depth 1 --single-branch --branch "$BRANCH" "$remote" "$folder"
    else
        git init --quiet --initial-branch "$BRANCH" "$folder"
        git -C "$folder" remote add origin "$remote"
    fi
    cp "$DIRECTORY/$NAME.svg" "$DIRECTORY/$NAME.json" "$folder/"
    git -C "$folder" add -- "$NAME.svg" "$NAME.json"
    if git -C "$folder" diff --cached --quiet; then
        echo "The badge is up to date"
        exit 0
    fi
    git -C "$folder" \
        -c user.name="github-actions[bot]" \
        -c user.email="41898282+github-actions[bot]@users.noreply.github.com" \
        commit --quiet --message "Update the coverage badge"
    if git -C "$folder" push --quiet origin "HEAD:refs/heads/$BRANCH"; then
        echo "Updated $GITHUB_SERVER_URL/$GITHUB_REPOSITORY/blob/$BRANCH/$NAME.svg"
        exit 0
    fi
    sleep "$((attempt * 3))"
done
echo "::error::The badge could not be pushed. The job needs the permission 'contents: write'."
exit 1
