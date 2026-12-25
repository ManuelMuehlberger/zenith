#!/usr/bin/env bash

# The checks the quality gate runs. CI and the git hooks both call this script,
# so a check added here runs in both places. "rules" and "affected" are the short
# form of "gate" for commits.

set -euo pipefail

usage() {
  echo "Usage: $0 [toolchain|deps|format|analyze|rules|affected|gate|build ...]" >&2
  echo "Runs toolchain, deps, format, analyze, gate and build when no step is named." >&2
  exit 1
}

# Git exports GIT_DIR and friends to hooks. Flutter reads its own version from
# git, so in a linked worktree it would report 0.0.0-unknown.
unset $(git rev-parse --local-env-vars)

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

. scripts/heavy_lock.sh

check_toolchain() {
  local required current
  required=$(cat .flutter-version)
  current=$(flutter --version --machine |
    python3 -c 'import json, sys; print(json.load(sys.stdin)["frameworkVersion"])')

  if [ "$current" != "$required" ]; then
    echo "This project needs Flutter $required, but flutter is $current." >&2
    echo "Run 'flutter upgrade', or change .flutter-version on purpose." >&2
    return 1
  fi
}

# Runs the tests that the change from HEAD to the checked commit can affect.
# Without coverage, which only means something for all tests together.
check_affected_tests() {
  local list tests=()
  list=$(python3 scripts/affected_tests.py HEAD "${GITHUB_SHA:-HEAD}")
  if [ -z "$list" ]; then
    echo "No test is affected."
    return 0
  fi

  while IFS= read -r test; do
    tests+=("$test")
  done <<<"$list"

  echo "Running ${#tests[@]} affected test files."
  # A few files are quick enough to run beside the checks of another checkout.
  if [ "${#tests[@]}" -gt 60 ]; then
    acquire_heavy_lock
  fi
  # Date handling can only go wrong where the clocks change.
  TZ=Europe/Berlin flutter test --reporter failures-only "${tests[@]}"
}

run_step() {
  echo "==> $1"
  case "$1" in
    toolchain) check_toolchain ;;
    deps) flutter pub get ;;
    format) dart format --output=none --set-exit-if-changed lib test ;;
    analyze) flutter analyze ;;
    rules) bash scripts/ci_quality_gate.sh --rules-only ;;
    affected) check_affected_tests ;;
    gate)
      acquire_heavy_lock
      bash scripts/ci_quality_gate.sh
      ;;
    build)
      acquire_heavy_lock
      flutter build apk --release
      ;;
    *) usage ;;
  esac
}

if [ "$#" -eq 0 ]; then
  set -- toolchain deps format analyze gate build
fi

for step in "$@"; do
  run_step "$step"
done
