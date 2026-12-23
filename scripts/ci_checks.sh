#!/usr/bin/env bash

# The checks the quality gate runs. CI and the git hooks both call this script,
# so a check added here runs in both places.

set -euo pipefail

usage() {
  echo "Usage: $0 [toolchain|deps|format|analyze|gate|build ...]" >&2
  echo "Runs every check in CI order when no step is named." >&2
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

run_step() {
  echo "==> $1"
  case "$1" in
    toolchain) check_toolchain ;;
    deps) flutter pub get ;;
    format) dart format --output=none --set-exit-if-changed lib test ;;
    analyze) flutter analyze ;;
    gate)
      acquire_heavy_lock
      bash scripts/ci_quality_gate.sh
      ;;
    build)
      acquire_heavy_lock
      flutter build apk --debug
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
