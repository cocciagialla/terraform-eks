#!/bin/sh
# Self-check of the pre-commit hook on a throwaway repository: sh .githooks/test.sh
# The fake secrets are generated at run time, so this file holds none.
# Run from a git hook, GIT_DIR and GIT_INDEX_FILE point at the real repository: drop them.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
HERE=$(cd "$(dirname "$0")" && pwd)
T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
cp "$HERE/../.gitleaks.toml" "$T/" && cd "$T" && git init -q . || exit 1
rnd() { LC_ALL=C tr -dc "$1" < /dev/urandom | head -c "$2"; }
FAIL=0
check() { # <name> <expected exit> <line>
  git rm -rq --cached --ignore-unmatch . ; printf '%s\n' "$3" > f.txt; git add f.txt
  out=$(sh "$HERE/pre-commit" 2>&1); rc=$?
  # Exit 1 also means "could not scan": a secret case passes only when gitleaks reports it.
  case $2:$out in 1:*"leaks found"*) ;; 1:*) rc="$rc without a finding" ;; esac
  [ "$rc" = "$2" ] || { echo "FAIL $1: exit $rc, expected $2"; printf '%s\n' "$out"; FAIL=1; }
}
AN='A-Za-z0-9'
check clean 0 'hello'
check aws 1 "AWS_ACCESS_KEY_ID=AKIA$(rnd A-Z2-7 16)"
check gitlab 1 "TOKEN=glpat-$(rnd $AN 20)"
check sk-env 1 "KEY=sk-$(rnd $AN 48)"
check sk-inline 1 "\$client->auth('sk-$(rnd $AN 48)');"
check task-slug 0 "branch: task-management-and-reporting-dashboard"
[ "$FAIL" = 0 ] && echo "pre-commit: all checks passed"
exit $FAIL
