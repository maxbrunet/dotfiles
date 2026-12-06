#!/usr/bin/env bash
set -euo pipefail

readonly HOST="${1?must provide HOST}"

ROOT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

export NIX_CONFIG='experimental-features = nix-command flakes'

readonly LUKS_KEY_FILE='/tmp/cryptroot.key'

if [[ -e "${LUKS_KEY_FILE}" || -L "${LUKS_KEY_FILE}" ]]; then
  echo ">>> Error: ${LUKS_KEY_FILE} already exists, remove it and retry." >&2
  exit 1
fi

read -rsp "Enter LUKS passphrase: " LUKS_PASSPHRASE
echo # Add newline after prompt
readonly LUKS_PASSPHRASE

KEY_FILE_CREATED=0
cleanup() {
  if [[ "${KEY_FILE_CREATED}" -eq 1 ]]; then
    rm -f "${LUKS_KEY_FILE}"
  fi
}
trap cleanup EXIT

# Create the passphrase file atomically with restrictive permissions. Noclobber
# makes the open O_EXCL, so it cannot follow a symlink planted in /tmp.
if ! (
  umask 077
  set -o noclobber
  printf '%s' "${LUKS_PASSPHRASE}" >"${LUKS_KEY_FILE}"
); then
  echo ">>> Error: failed to create ${LUKS_KEY_FILE} securely." >&2
  exit 1
fi
KEY_FILE_CREATED=1

echo '>>> Mounting system volumes...'
DISKO_MOUNT="$(
  nix build --no-link --print-out-paths \
    ".#nixosConfigurations.${HOST}.config.system.build.mountScript"
)"
"${DISKO_MOUNT}"

echo '>>> Done.'
