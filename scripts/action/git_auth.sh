#!/bin/bash
# To be sourced: lets git use TOKEN without writing it to a file or into the arguments of a command.
encoded="$(printf 'x-access-token:%s' "$TOKEN" | base64 | tr -d '\n')"
echo "::add-mask::$encoded"
export GIT_CONFIG_COUNT=1
export GIT_CONFIG_KEY_0="http.$GITHUB_SERVER_URL/.extraheader"
export GIT_CONFIG_VALUE_0="AUTHORIZATION: basic $encoded"
export GIT_TERMINAL_PROMPT=0
# Read by the scripts that source this one.
# shellcheck disable=SC2034
remote="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY.git"
