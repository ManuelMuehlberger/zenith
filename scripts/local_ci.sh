#!/usr/bin/env bash

# Runs the CI checks on a local commit, compared against main the way a pull
# request is.

set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <commit>" >&2
  exit 1
fi

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

# .ci-base names the branch that pull requests of this branch go into.
main_ref=${CI_MAIN_REF:-$(cat .ci-base 2>/dev/null || echo origin/main)}
if ! base_sha=$(git merge-base "$main_ref" "$1"); then
  echo "Cannot compare with $main_ref. Run 'git fetch origin' first." >&2
  exit 1
fi

if [ -n "$(git status --porcelain --untracked-files=normal | grep -v '^[MADRC] ')" ]; then
  echo "Note: unstaged or untracked files are present. The checks read the"
  echo "working tree, so CI may see something different."
fi

exec env \
  GITHUB_EVENT_NAME=pull_request \
  GITHUB_BASE_SHA="$base_sha" \
  GITHUB_SHA="$1" \
  "$repo_root/scripts/ci_checks.sh"
