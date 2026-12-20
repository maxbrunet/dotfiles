#!/usr/bin/env bash
set -euo pipefail

export NIX_CONFIG='experimental-features = nix-command flakes'

ROOT_DIR="$(cd -P "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT_DIR}"

readonly HOST="${1?must provide HOST}"
readonly ROOT_DIR
readonly HOST_DIR="${ROOT_DIR}/nix/hosts/${HOST}"
readonly MOUNTPOINT='/mnt'
readonly LUKS_KEY_FILE='/run/cryptroot.key'

# Refuse a key file that this script did not create. /run is root-owned, so an
# unprivileged user cannot pre-create it; keep the guard as a safety net.
if [[ -e "${LUKS_KEY_FILE}" || -L "${LUKS_KEY_FILE}" ]]; then
  echo ">>> Error: ${LUKS_KEY_FILE} already exists, remove it and retry." >&2
  exit 1
fi

read -rsp "Enter new password: " PASSWORD
echo
read -rsp "Confirm new password: " PASSWORD2
echo
readonly PASSWORD PASSWORD2

if [[ "${PASSWORD}" != "${PASSWORD2}" ]]; then
  echo ">>> Error: passwords do not match."
  exit 1
fi

if [[ ${#PASSWORD} -lt 12 ]]; then
  echo ">>> Error: password must be at least 12 characters." >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
readonly TMP_DIR
KEY_FILE_CREATED=0
cleanup() {
  if [[ "${KEY_FILE_CREATED}" -eq 1 ]]; then
    rm -f "${LUKS_KEY_FILE}"
  fi
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

# Create the passphrase file atomically with restrictive permissions. Noclobber
# makes the open O_EXCL, so it cannot follow a pre-existing symlink.
if ! (
  umask 077
  set -o noclobber
  printf '%s' "${PASSWORD}" >"${LUKS_KEY_FILE}"
); then
  echo ">>> Error: failed to create ${LUKS_KEY_FILE} securely." >&2
  exit 1
fi
KEY_FILE_CREATED=1

echo '>>> Partitioning and formatting disk...'
DISKO="$(
  nix build --no-link --print-out-paths \
    ".#nixosConfigurations.${HOST}.config.system.build.diskoScript"
)"
"${DISKO}"

echo '>>> Generating LUKS key file...'
dd bs=4096 count=1 iflag=fullblock if=/dev/random of="${TMP_DIR}/keyfile.bin"
chmod 000 "${TMP_DIR}/keyfile.bin"
cryptsetup luksAddKey /dev/disk/by-partlabel/primary --key-file="${LUKS_KEY_FILE}" "${TMP_DIR}/keyfile.bin"
rm -f "${LUKS_KEY_FILE}"
KEY_FILE_CREATED=0

echo '>>> Moving LUKS key file to target...'
mkdir -p "${MOUNTPOINT}/boot/initrd"
mv "${TMP_DIR}/keyfile.bin" "${MOUNTPOINT}/boot/initrd/keyfile.bin"

echo '>>> Generating hardware configuration...'
rm -f "${HOST_DIR}/hardware-configuration.nix"
nixos-generate-config --root "${MOUNTPOINT}" --dir "${HOST_DIR}"
rm -f "${HOST_DIR}/configuration.nix"

echo '>>> Copying NixOS configuration to target...'
mkdir -p "${MOUNTPOINT}/etc"
cp -a "${ROOT_DIR}" "${MOUNTPOINT}/etc/nixos"

echo '>>> Installing NixOS...'
nixos-install --verbose --no-root-passwd --root "${MOUNTPOINT}" --flake ".#${HOST}"

nixos-enter --root "${MOUNTPOINT}" -- bash -e 3<<<"maxime:${PASSWORD}" <<'EOF'
  echo '>>> Re-configuring NixOS configuration for user...'
  chown -R maxime:users /etc/nixos
  git --git-dir=/etc/nixos/.git remote set-url origin git@github.com:maxbrunet/dotfiles.git

  echo '>>> Setting user password...'
  chpasswd <&3
EOF

echo '>>> All done! Ready to reboot.'
