#!/usr/bin/env bash

# Runs the CI checks on a local commit, compared against main the way a pull
# request is. With steps named, only those. Code that passed all of them is not
# checked again.

set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <commit> [step ...]" >&2
  exit 1
fi

commit=$1
shift

repo_root=$(git rev-parse --show-toplevel)
cd "$repo_root"

# .ci-base names the branch that pull requests of this branch go into.
main_ref=${CI_MAIN_REF:-$(cat .ci-base 2>/dev/null || echo origin/main)}
if ! base_sha=$(git merge-base "$main_ref" "$commit"); then
  echo "Cannot compare with $main_ref. Run 'git fetch origin' first." >&2
  exit 1
fi

# Whether the working tree, which the checks read, is what the commit holds.
matches_commit() {
  git diff --quiet "$commit" -- &&
    [ -z "$(git ls-files --others --exclude-standard)" ]
}

# The same files compared with the same base give the same result.
passed="$(cd "$(git rev-parse --git-common-dir)" && pwd)/zenith-passed"
passed+="/$(git rev-parse "$commit^{tree}")-$(git rev-parse "$base_sha^{tree}")"
if [ "$#" -eq 0 ] && [ -e "$passed" ] && matches_commit; then
  echo "This code already passed all checks."
  exit 0
fi

if [ -n "$(git status --porcelain --untracked-files=normal | grep -v '^[MADRC] ')" ]; then
  echo "Note: unstaged or untracked files are present. The checks read the"
  echo "working tree, so CI may see something different."
fi

env \
  GITHUB_EVENT_NAME=pull_request \
  GITHUB_BASE_SHA="$base_sha" \
  GITHUB_SHA="$commit" \
  "$repo_root/scripts/ci_checks.sh" "$@"

if [ "$#" -eq 0 ] && matches_commit; then
  mkdir -p "$(dirname "$passed")"
  : >"$passed"
fi
