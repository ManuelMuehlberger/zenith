# CI Toolchain Image

## Purpose

The main quality gate runs on a self-hosted Gitea runner that starts a fresh
container for every job. Reinstalling Java, Flutter, and Android SDK components
on every run is slow and adds avoidable network variance.

This repo now includes a dedicated CI toolchain image pipeline that:

1. Builds a reusable container image with Java 21, Flutter, Android build
   tooling, gcc and make preinstalled.
2. Rebuilds that image for the Flutter version in `.flutter-version`.
3. Promotes a floating image tag that the runner can use directly, while keeping
   immutable build tags for auditability and rollback.

## Files

- `.ci/toolchain-image/Dockerfile`: builds the reusable CI image.
- `scripts/resolve_flutter_stable.py`: resolves Flutter stable metadata from the
  official Flutter release manifests for Linux and macOS.
- `scripts/ci_image_smoke_test.sh`: validates a candidate image against this repo.
- `.gitea/workflows/refresh-ci-image.yml`: builds, validates, and promotes the
  CI image.
- `.gitea/workflows/quality-gate.yml`: detects whether the runner already has a
  prebuilt toolchain and only sets them up when it does not.

## What Changes In Main CI

The main quality gate currently has:

1. An Android/Linux job on `ubuntu-latest`

Behavior:

1. If the runner image already contains Java 21 and the pinned Flutter
   release, the workflow skips the setup steps for them.
2. If the runner image does not provide them, the workflow installs Java from the
   Ubuntu packages and Flutter from the official release archive.
   Java 21 is the minimum: the lint of a release build crashes on Java 17.
3. If gcc or make is missing, the workflow installs them too. The tests need
   them to build libsodium. The Android Gradle Plugin fetches a missing NDK.
4. The Android job uploads the generated release APK for 2 days as a workflow artifact.

That keeps rollout safe. The repo can land the image automation before the
runner label is changed, and the runner can switch later without breaking CI.

## Tag Model

The refresh workflow publishes three tag shapes:

1. Immutable build tag: `flutter-<version>-<source-hash>`
2. Version alias: `flutter-<version>`
3. Promoted stable alias: `flutter-stable`

Example:

- `registry.example.com/manu/zenith-ci:flutter-3.41.9-a1b2c3d4e5f6`
- `registry.example.com/manu/zenith-ci:flutter-3.41.9`
- `registry.example.com/manu/zenith-ci:flutter-stable`

The immutable tag changes whenever either of these changes:

1. Flutter stable version
2. CI image source definition, such as the Dockerfile, smoke test, or refresh workflow logic

That avoids the common problem where a Dockerfile changes but an old version-only
tag still looks current.

## Automatic Refresh Flow

`.gitea/workflows/refresh-ci-image.yml` runs in three cases:

1. On a schedule
2. Manually through `workflow_dispatch`
3. On `main` when the CI image definition files change

Its flow is:

1. Resolve the release named in `.flutter-version`, or an explicit version when
   one is provided manually.
2. Compute a source hash from the image definition files.
3. Build the immutable image if that exact build does not already exist.
4. Smoke-validate the image against the checked-out repo.
5. Promote `flutter-<version>` and `flutter-stable` only after validation passes.

A new Flutter release is adopted by changing `.flutter-version` in a pull
request, never automatically.

## Smoke Validation

The image refresh workflow validates the candidate image by running:

1. `flutter --version`
2. `dart --version`
3. `java -version`
4. `flutter doctor -v`
5. `flutter pub get`
6. `dart format --output=none --set-exit-if-changed lib test`
7. `flutter analyze`
8. A focused Flutter test slice, with libsodium built by gcc
9. `flutter build apk --release`, with libsodium built by the NDK

This is intentionally lighter than the full quality gate, but still strong
enough to prevent obviously broken toolchain promotions.

## Registry Configuration

Create these repo variables:

1. `CI_IMAGE_REGISTRY`: registry host, for example `mygit.7cc.xyz`
2. `CI_IMAGE_REPOSITORY`: repository path, for example `manu/zenith-ci`

Create these repo secrets:

1. `CI_IMAGE_REGISTRY_USERNAME`
2. `CI_IMAGE_REGISTRY_PASSWORD`

The credentials must be able to push container images to the configured
repository.

## Android Signing Key

The quality gate signs the release APK with a permanent key: a PKCS12 keystore
with the alias `zenith`, whose password also protects the key. It lives in two
repo secrets:

1. `ANDROID_KEYSTORE_BASE64`: the keystore file, base64 encoded
2. `ANDROID_KEYSTORE_PASSWORD`

`scripts/ci_signing_key.sh` writes the keystore outside the checkout just before
the build, removes it afterwards, and then compares the certificate of the APK
with the SHA-256 fingerprint in `android/signing-certificate.sha256`. A missing
secret fails the job. Only a pull request from a fork, which gets no secrets,
is built with a throwaway debug key instead. The image refresh workflow only
smoke-tests and uses no key.

To build with the permanent key locally, set `ANDROID_KEYSTORE_PATH` to the
absolute path of the keystore and `ANDROID_KEYSTORE_PASSWORD` to its password.
With neither set, the debug key is used.

### Restore

The secrets cannot be read back, so keep a copy of the keystore and its password
outside Gitea, for example in a password manager. To set the secrets again,
enter the output of `base64 -i zenith-release.p12` and the password under
Settings, Actions, Secrets of the repository.

### Replace

Android installs an update only if it is signed with the same key. After a
change of key, every phone has to uninstall the app once, which deletes its
data, so export a backup first. Replace the key only if it is lost or leaked:

1. `keytool -genkeypair -storetype PKCS12 -keystore zenith-release.p12 -alias zenith -keyalg RSA -keysize 4096 -validity 14600 -dname CN=Zenith`
2. Set both secrets as above.
3. Put the new fingerprint into `android/signing-certificate.sha256`, in lower
   case without colons:
   `keytool -list -v -keystore zenith-release.p12 | sed -n 's/.*SHA256: //p' | tr -d : | tr A-F a-f`

## Runner Configuration

Two runner labels are involved.

### Main CI Runner

The Android quality gate continues to run on `ubuntu-latest`, but the label
should point at the promoted image instead of the generic act image.

Recommended label mapping:

```text
ubuntu-latest:docker://mygit.7cc.xyz/manu/zenith-ci:flutter-stable
```

If you also use `ubuntu-22.04`, point it at the same image unless you have a
reason to keep a separate mapping.

### Image Builder Runner

The image refresh workflow runs on `ci-image-builder` and expects Docker build
and push capability. The cleanest option is a dedicated host-style runner label:

```text
ci-image-builder:host
```

That runner must have:

1. Docker CLI available
2. Permission to talk to the Docker daemon
3. Network access to your container registry

## Required Runner Behavior

For the promoted floating tag to be picked up automatically, keep runner image
pull behavior enabled. In `act_runner` config that means:

```yaml
container:
  force_pull: true
```

Without `force_pull: true`, the runner may keep using an older cached image even
after `flutter-stable` has been promoted.

For your Docker-based Gitea setup, keep the runner on the internal Gitea network
as well:

```yaml
container:
  network: gitea_gitea
```

## Manual Operations

You can trigger `.gitea/workflows/refresh-ci-image.yml` manually to:

1. Rebuild the current stable image
2. Force a rebuild of an existing immutable tag
3. Test a specific stable Flutter version before the scheduled refresh picks it up

The workflow accepts:

1. `flutter_version`: optional exact stable version
2. `force_rebuild`: optional boolean

## Rollback

Rollback is a promotion operation, not a rebuild.

To roll back, retag a previously known-good immutable image as `flutter-stable`
and push it again.

Example:

```sh
docker pull registry.example.com/manu/zenith-ci:flutter-3.41.9-a1b2c3d4e5f6
docker tag \
  registry.example.com/manu/zenith-ci:flutter-3.41.9-a1b2c3d4e5f6 \
  registry.example.com/manu/zenith-ci:flutter-stable
docker push registry.example.com/manu/zenith-ci:flutter-stable
```

The next job will then pull the rolled-back promoted tag.

## Updating Android SDK Packages

The Docker image currently preinstalls:

1. Android platform API 37.0, which the app compiles against
2. Android platform API 36
3. Build tools 36.0.0
4. Android platform API 35
5. Build tools 35.0.0
6. NDK 30.0.16248370

The NDK must be the one that `ndkVersion` in `android/app/build.gradle.kts`
names, and must know the `minSdk` there: `ls` its
`toolchains/llvm/prebuilt/*/sysroot/usr/lib/aarch64-linux-android`. libsodium is
built with it. If several are installed, Flutter takes the newest one for that,
whatever `ndkVersion` says.

From API 37 on the package names have a minor version, `platforms;android-37.0`,
while `compileSdk` in `android/app/build.gradle.kts` stays a plain number.

If a future Flutter stable release or Android Gradle Plugin bump needs a newer
Android SDK platform or build tools version, update the args in
`.ci/toolchain-image/Dockerfile`. The refresh workflow will fail smoke
validation instead of silently promoting a broken image.
