#!/bin/bash
# Fetches the numbers on the badge branch to compare with. Sets the output 'file' if there are any.
set -euo pipefail
# shellcheck source=scripts/action/git_auth.sh
. "$(dirname "$0")/git_auth.sh"

if [ -z "$(git ls-remote --heads "$remote" "refs/heads/$BRANCH")" ]; then
    echo "There is no branch '$BRANCH' yet, so there is nothing to compare with"
    exit 0
fi
folder="$(mktemp -d "$RUNNER_TEMP/baseline.XXXXXX")"
git clone --quiet --depth 1 --single-branch --branch "$BRANCH" "$remote" "$folder"
if [ -f "$folder/$NAME.json" ]; then echo "file=$folder/$NAME.json" >>"$GITHUB_OUTPUT"; fi
