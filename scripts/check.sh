#!/usr/bin/env bash
# Check the preseed, the SSH public key, and the post-install script before a build.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

"$script_dir/init.sh"

for cmd in xorriso cpio gzip find sed mktemp; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "Missing dependency: $cmd" >&2
        exit 1
    }
done

for file in "$PRESEED" "$POST_INSTALL" "$AUTHORIZED_KEYS"; do
    if [[ ! -r $file ]]; then
        echo "Cannot read: $file" >&2
        exit 1
    fi
done

if command -v debconf-set-selections >/dev/null 2>&1; then
    debconf-set-selections -c "$PRESEED" || {
        echo "Preseed validation failed: $PRESEED" >&2
        exit 1
    }
else
    echo "debconf-set-selections not available; skipping preseed syntax check."
fi

if ! sh -n "$POST_INSTALL"; then
    echo "Shell syntax error in: $POST_INSTALL" >&2
    exit 1
fi

if [[ ! $DEBIAN_USER =~ ^[a-z_][a-z0-9_-]*$ ]]; then
    echo "Invalid DEBIAN_USER: $DEBIAN_USER" >&2
    exit 1
fi

if grep -Eq -- 'BEGIN [A-Z0-9 ]*PRIVATE KEY' "$PRESEED" "$AUTHORIZED_KEYS"; then
    echo "Private key material found in the preseed or $AUTHORIZED_KEYS." >&2
    echo "Add only your public key. Never commit a private key." >&2
    exit 1
fi

key_pattern='(ssh-(ed25519|rsa|dss)|ecdsa-sha2-nistp(256|384|521)|sk-ssh-ed25519@openssh\.com|sk-ecdsa-sha2-nistp256@openssh\.com)[[:space:]]+[A-Za-z0-9+/]+=*'
if ! grep -Eq -- "$key_pattern" "$AUTHORIZED_KEYS"; then
    echo "No SSH public key found in: $AUTHORIZED_KEYS" >&2
    echo "Copy a public key into $SSH_DIR so init.sh can regenerate it." >&2
    exit 1
fi

printf 'Preseed, key, and post-install script look good.\n'
