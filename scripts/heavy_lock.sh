#!/usr/bin/env bash

# Sourced by ci_checks.sh. Several checkouts on one computer take turns with the
# heavy steps: whoever creates the lock directory in the shared git folder runs.
# The directory holds one file, named after the process id of its owner.

heavy_lock_owned=""

release_heavy_lock() {
  [ -n "$heavy_lock_owned" ] || return 0
  rm -f "$heavy_lock_owned/$$"
  rmdir "$heavy_lock_owned" 2>/dev/null || true
  heavy_lock_owned=""
}

# Waits until this process holds the lock. It is released when the shell exits.
# Calling it again, also from a child process, does nothing.
acquire_heavy_lock() {
  local lock poll owner waiting="" empty_polls=0
  lock="$(cd "$(git rev-parse --git-common-dir)" && pwd)/zenith-heavy.lock"
  poll=${ZENITH_LOCK_POLL_SECONDS:-5}

  [ "${ZENITH_HEAVY_LOCK:-}" != "$lock" ] || return 0

  trap release_heavy_lock EXIT
  trap 'exit 130' INT
  trap 'exit 143' TERM

  while true; do
    if mkdir "$lock" 2>/dev/null && : 2>/dev/null >"$lock/$$"; then
      break
    fi

    owner=$(ls "$lock" 2>/dev/null | head -n1)
    if [ -z "$owner" ]; then
      # The owner is between creating the directory and naming itself, or was
      # killed there. Only an empty directory can be removed.
      empty_polls=$((empty_polls + 1))
      if [ "$empty_polls" -ge 3 ]; then
        rmdir "$lock" 2>/dev/null || true
      fi
    elif ! ps -p "$owner" >/dev/null 2>&1; then
      # Renaming succeeds for only one of several waiting processes.
      if mv "$lock/$owner" "$lock/$$" 2>/dev/null; then
        echo "Took over the lock of process $owner, which is gone."
        break
      fi
    else
      empty_polls=0
      if [ -z "$waiting" ]; then
        echo "Waiting for process $owner to finish its heavy checks ($lock)."
        waiting=yes
      fi
    fi

    sleep "$poll"
  done

  heavy_lock_owned="$lock"
  export ZENITH_HEAVY_LOCK="$lock"
}
