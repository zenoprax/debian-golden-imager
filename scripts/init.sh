#!/usr/bin/env bash
# Copy all local SSH public keys into `authorized_keys` for later installation.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

mkdir -p -- "$CACHE_DIR" "$SSH_DIR" "$(dirname -- "$AUTHORIZED_KEYS")"

keys=()
for key in "$SSH_DIR"/*.pub; do
    [[ -r $key ]] && keys+=("$key")
done

if (( ${#keys[@]} == 0 )); then
    echo "No SSH public keys found; copy yours into $SSH_DIR."
    echo "Continuing with the existing $AUTHORIZED_KEYS file in 30 seconds."
    sleep 30
    exit 0
fi

: > "$AUTHORIZED_KEYS"
for key in "${keys[@]}"; do
    awk 'NF { print }' "$key" >> "$AUTHORIZED_KEYS"
    echo "Added $key."
done
echo "Created $AUTHORIZED_KEYS from ${#keys[@]} key file(s)."
