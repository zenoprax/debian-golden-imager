#!/usr/bin/env bash
# GPG signature verification functions.

# Verify the GPG signature of the checksum file.
fetch_verify_signature() {
    local keyring=$_fetch_tmp/keyring.gpg status

    command -v gpg >/dev/null 2>&1 && command -v gpgv >/dev/null 2>&1 || {
        echo "Missing dependency for signature verification: gpg and gpgv" >&2
        return 2
    }

    fetch_ensure_cached "$SIGNATURE_URL" "$SIGNATURE_FILE" || {
        echo "Could not retrieve the signature from $SIGNATURE_URL" >&2
        return 2
    }

    fetch_ensure_cached "$SIGNING_KEY_URL" "$SIGNING_KEY_FILE" || {
        echo "Could not retrieve the signing key from $SIGNING_KEY_URL" >&2
        return 2
    }

    gpg --batch --yes --dearmor --output "$keyring" "$SIGNING_KEY_FILE" || {
        echo "Could not prepare the signing key from $SIGNING_KEY_FILE" >&2
        return 2
    }

    gpgv --keyring "$keyring" "$SIGNATURE_FILE" "$CHECKSUM_FILE" && return 0

    status=$?
    if (( status == 1 )); then
        echo "Invalid signature for $CHECKSUM_FILE" >&2
        return 1
    fi
    echo "Signature verification failed for $CHECKSUM_FILE (status $status)" >&2
    return 2
}

# Ask user for confirmation to proceed without signature verification.
fetch_confirm_proceed() {
    local answer
    echo "Signature verification could not run; the ISO checksum is still verified." >&2
    [[ -t 0 ]] || {
        echo "No interactive terminal is available to ask; aborting." >&2
        return 1
    }
    while true; do
        read -r -p "Continue without signature verification? [y/n] " answer
        case ${answer,,} in
            y|yes) return 0 ;;
            n|no) echo "Aborted." >&2; return 1 ;;
            *) echo "Answer y or n." ;;
        esac
    done
}

# Verify the ISO checksum against the checksum file.
fetch_verify_checksum() {
    local iso_name=$(basename -- "$INPUT_ISO")
    local expected=$(awk -v n="$iso_name" '{ p=$2; sub(/^\.\//, "", p); if (p == n) { print $1; exit } }' "$CHECKSUM_FILE")
    [[ -n $expected ]] || { echo "No checksum for $iso_name in $CHECKSUM_FILE" >&2; return 1; }

    local actual
    read -r actual _ < <(sha256sum -- "$INPUT_ISO")
    [[ ${actual,,} == "${expected,,}" ]] || {
        echo "Checksum mismatch for $iso_name: expected $expected, got $actual" >&2
        return 1
    }

    echo "Verified $iso_name"
}