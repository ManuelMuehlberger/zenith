#!/usr/bin/env bash

# The Android release key in the quality gate. "prepare" writes the keystore of
# the secrets to a file outside the checkout and hands its path on as the step
# output "path". "remove" deletes it. "verify" checks that an APK carries the
# certificate of that key. Nothing here prints a secret, so never trace it.

set -euo pipefail

usage() {
  echo "Usage: $0 prepare | remove <keystore> | verify <apk>" >&2
  exit 1
}

prepare() {
  : "${GITHUB_OUTPUT:?}"
  if [ -z "${ANDROID_KEYSTORE_BASE64:-}" ] || [ -z "${ANDROID_KEYSTORE_PASSWORD:-}" ]; then
    if [ "${FROM_FORK:-}" = true ]; then
      echo "A pull request from a fork gets no secrets. Signing with a throwaway debug key: this APK does not install over earlier ones."
      echo "path=" >>"$GITHUB_OUTPUT"
      return
    fi
    echo "The secrets ANDROID_KEYSTORE_BASE64 and ANDROID_KEYSTORE_PASSWORD are required. See docs/ci_toolchain_image.md." >&2
    return 1
  fi

  local keystore
  umask 077
  keystore=$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/zenith-keystore.XXXXXX")
  if ! printf '%s' "$ANDROID_KEYSTORE_BASE64" | base64 --decode >"$keystore"; then
    rm -f "$keystore"
    echo "The secret ANDROID_KEYSTORE_BASE64 is not valid base64." >&2
    return 1
  fi
  echo "path=$keystore" >>"$GITHUB_OUTPUT"
}

find_apksigner() {
  command -v apksigner && return
  local sdk=${ANDROID_HOME:-${ANDROID_SDK_ROOT:-}} found
  found=$(ls "$sdk"/build-tools/*/apksigner 2>/dev/null | sort -V | tail -n1)
  if [ -z "$found" ]; then
    echo "apksigner not found. Set ANDROID_HOME to an Android SDK with build tools." >&2
    return 1
  fi
  echo "$found"
}

verify() {
  local apk=$1 apksigner expected report actual
  apksigner=$(find_apksigner)
  expected=$(cat "$(dirname "$0")/../android/signing-certificate.sha256")
  report=$("$apksigner" verify --print-certs "$apk")
  # Every signer of every signature scheme, but not a store's source stamp.
  actual=$(printf '%s\n' "$report" |
    sed -n '/Source Stamp/!s/^.*certificate SHA-256 digest: //p' | sort -u)

  if [ "$actual" != "$expected" ]; then
    echo "$apk is not signed with the permanent key." >&2
    echo "Expected certificate $expected" >&2
    echo "Found certificate    ${actual:-none}" >&2
    return 1
  fi
  echo "Signed with the permanent key, certificate $actual."
}

case "${1:-}" in
  prepare) prepare ;;
  remove)
    [ "$#" -eq 2 ] || usage
    # The path is empty when no keystore was written.
    [ -z "$2" ] || rm -f "$2"
    ;;
  verify)
    [ "$#" -eq 2 ] || usage
    verify "$2"
    ;;
  *) usage ;;
esac
