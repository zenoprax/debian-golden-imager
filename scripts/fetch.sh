#!/usr/bin/env bash
# Fetch the ISO, checksum, signature, and signing key into CACHE_DIR, then verify.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

# Already handled by `init.sh` but duplicating here for debugging purposes
mkdir -p -- "$CACHE_DIR"

skip_signing=$SKIP_SIGNING
while (($#)); do
    case $1 in
        --skip-signing) skip_signing=true ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

command -v curl >/dev/null 2>&1 || { echo "Missing dependency: curl" >&2; exit 1; }
command -v sha256sum >/dev/null 2>&1 || { echo "Missing dependency: sha256sum" >&2; exit 1; }

for name in ISO_URL CHECKSUM_URL SIGNATURE_URL SIGNING_KEY_URL; do
    [[ -n ${!name} ]] || { echo "$name is not set" >&2; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT

download() {
    echo "Downloading $1"
    curl -fL --retry 3 --output "$2" "$1"
}

# Reuse a cached artifact when readable; otherwise fetch it into the cache.
ensure_cached() {
    local url=$1 dest=$2 name
    if [[ -r $dest ]]; then
        echo "Using cached $dest"
        return 0
    fi
    name=$(basename -- "$dest")
    mkdir -p -- "$(dirname -- "$dest")" || return 1
    download "$url" "$tmp/$name" || return 1
    mv -- "$tmp/$name" "$dest" || return 1
}

confirm_proceed() {
    local answer
    echo "Signature verification could not run; the ISO checksum is still verified." >&2
    if [[ ! -t 0 ]]; then
        echo "No interactive terminal is available to ask; aborting." >&2
        exit 1
    fi
    while true; do
        read -r -p "Continue without signature verification? [y/n] " answer
        case ${answer,,} in
            y|yes) return 0 ;;
            n|no) echo "Aborted." >&2; exit 1 ;;
            *) echo "Answer y or n." ;;
        esac
    done
}

verify_signature() {
    local keyring=$tmp/keyring.gpg status

    if ! command -v gpg >/dev/null 2>&1 || ! command -v gpgv >/dev/null 2>&1; then
        echo "Missing dependency for signature verification: gpg and gpgv" >&2
        return 2
    fi

    if ! ensure_cached "$SIGNATURE_URL" "$SIGNATURE_FILE"; then
        echo "Could not retrieve the signature from $SIGNATURE_URL" >&2
        return 2
    fi

    if ! ensure_cached "$SIGNING_KEY_URL" "$SIGNING_KEY_FILE"; then
        echo "Could not retrieve the signing key from $SIGNING_KEY_URL" >&2
        return 2
    fi

    if ! gpg --batch --yes --dearmor --output "$keyring" "$SIGNING_KEY_FILE"; then
        echo "Could not prepare the signing key from $SIGNING_KEY_FILE" >&2
        return 2
    fi

    if gpgv --keyring "$keyring" "$SIGNATURE_FILE" "$CHECKSUM_FILE"; then
        return 0
    else
        status=$?
    fi

    if (( status == 1 )); then
        echo "Invalid signature for $CHECKSUM_FILE" >&2
        return 1
    fi
    echo "Signature verification failed for $CHECKSUM_FILE (status $status)" >&2
    return 2
}

# Populate the cache first.
ensure_cached "$CHECKSUM_URL" "$CHECKSUM_FILE" || {
    echo "Could not retrieve the checksum from $CHECKSUM_URL" >&2
    exit 1
}

if [[ $skip_signing != true ]]; then
    if verify_signature; then
        echo "Verified signature for $CHECKSUM_FILE"
    else
        status=$?
        if (( status == 1 )); then
            exit 1
        fi
        confirm_proceed
    fi
else
    echo "Skipping signature verification"
fi

ensure_cached "$ISO_URL" "$INPUT_ISO" || {
    echo "Could not retrieve the ISO from $ISO_URL" >&2
    exit 1
}

iso_name=$(basename -- "$INPUT_ISO")
expected=$(awk -v n="$iso_name" '{ p=$2; sub(/^\.\//, "", p); if (p == n) { print $1; exit } }' "$CHECKSUM_FILE")
[[ -n $expected ]] || { echo "No checksum for $iso_name in $CHECKSUM_FILE" >&2; exit 1; }

read -r actual _ < <(sha256sum -- "$INPUT_ISO")
if [[ ${actual,,} != "${expected,,}" ]]; then
    echo "Checksum mismatch for $iso_name: expected $expected, got $actual" >&2
    exit 1
fi

echo "Verified $iso_name"
