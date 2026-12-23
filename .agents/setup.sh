#!/usr/bin/env bash
set -euo pipefail

# Idempotent, non-interactive environment setup for X-Link Android (AGP 9.1.1 / Gradle 9.3.1).
# Run from the repository root: bash .agents/setup.sh

GRADLE_VERSION="9.3.1"
GRADLE_BASE_DIR="${HOME}/.local/gradle"
GRADLE_DIR="${GRADLE_BASE_DIR}/gradle-${GRADLE_VERSION}"
GRADLE_URL="https://services.gradle.org/distributions/gradle-${GRADLE_VERSION}-bin.zip"

ANDROID_SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/opt/android-sdk}}"
SDKMANAGER="${ANDROID_SDK}/cmdline-tools/latest/bin/sdkmanager"
if ! [ -x "${SDKMANAGER}" ] && command -v sdkmanager >/dev/null 2>&1; then
  SDKMANAGER="$(command -v sdkmanager)"
fi

# Ensure non-interactive bash shells read exported PATH/env variables from ~/.bashrc.
if [ -f "${HOME}/.bashrc" ]; then
  sed -i '/case \$- in/,/esac/d' "${HOME}/.bashrc" 2>/dev/null || true
fi

persist_bashrc_line() {
  local line="$1"
  touch "${HOME}/.bashrc"
  grep -qxF "${line}" "${HOME}/.bashrc" || echo "${line}" >> "${HOME}/.bashrc"
}

# 1. Install Gradle 9.3.1 (required by AGP 9.1.1 and gradle/wrapper/gradle-wrapper.properties).
if [ ! -x "${GRADLE_DIR}/bin/gradle" ]; then
  echo "Installing Gradle ${GRADLE_VERSION} into ${GRADLE_DIR}..."
  mkdir -p "${GRADLE_BASE_DIR}"
  tmp_zip="$(mktemp -t gradle-XXXXXX.zip)"
  trap 'rm -f "${tmp_zip}"' EXIT
  curl -fsSL "${GRADLE_URL}" -o "${tmp_zip}"
  unzip -q "${tmp_zip}" -d "${GRADLE_BASE_DIR}"
  rm -f "${tmp_zip}"
  trap - EXIT
else
  echo "Gradle ${GRADLE_VERSION} already installed at ${GRADLE_DIR}."
fi

export PATH="${GRADLE_DIR}/bin:${PATH}"
export ANDROID_HOME="${ANDROID_SDK}"
export ANDROID_SDK_ROOT="${ANDROID_SDK}"

persist_bashrc_line "export ANDROID_HOME=\"${ANDROID_SDK}\""
persist_bashrc_line "export ANDROID_SDK_ROOT=\"${ANDROID_SDK}\""
persist_bashrc_line "export PATH=\"${GRADLE_DIR}/bin:\$PATH\""

# 2. Install required Android SDK components for compileSdk 36.1 and AGP 9.1.1.
if [ -x "${SDKMANAGER}" ]; then
  missing_pkgs=()
  [ -d "${ANDROID_SDK}/platforms/android-36.1" ] || missing_pkgs+=("platforms;android-36.1")
  [ -d "${ANDROID_SDK}/build-tools/36.0.0" ] || missing_pkgs+=("build-tools;36.0.0")

  if [ "${#missing_pkgs[@]}" -gt 0 ]; then
    echo "Installing Android SDK packages: ${missing_pkgs[*]}"
    yes | "${SDKMANAGER}" --sdk_root="${ANDROID_SDK}" --licenses >/dev/null || true
    "${SDKMANAGER}" --sdk_root="${ANDROID_SDK}" "${missing_pkgs[@]}"
  else
    echo "Required Android SDK packages already installed."
  fi
else
  echo "Warning: sdkmanager not found under ${ANDROID_SDK}; skipping SDK package installation." >&2
fi

# 3. Write local.properties if missing (gitignored).
if [ ! -f "local.properties" ]; then
  printf 'sdk.dir=%s\n' "${ANDROID_SDK}" > local.properties
  echo "Created local.properties pointing to ${ANDROID_SDK}."
else
  echo "local.properties already exists."
fi

# 4. Generate debug.keystore if missing (gitignored; matches app/build.gradle.kts debugConfig).
if [ ! -f "debug.keystore" ]; then
  keytool -genkeypair -keystore debug.keystore \
    -storepass android -alias androiddebugkey -keypass android \
    -keyalg RSA -keysize 2048 -validity 10000 \
    -dname "CN=Android Debug,O=Android,C=US"
  echo "Generated debug.keystore."
else
  echo "debug.keystore already exists."
fi

echo "Setup complete:"
"${GRADLE_DIR}/bin/gradle" --version | head -n 6
