#!/usr/bin/env bash
# Content validation functions for preseed, post-install, and SSH keys.

# Validate preseed syntax with debconf-set-selections if available.
check_preseed_syntax() {
    local preseed=$1
    if command -v debconf-set-selections >/dev/null 2>&1; then
        debconf-set-selections -c "$preseed" || {
            echo "Preseed validation failed: $preseed" >&2
            return 1
        }
    else
        echo "debconf-set-selections not available; skipping preseed syntax check."
    fi
}

# Validate shell script syntax.
check_script_syntax() {
    local script=$1
    sh -n "$script" || {
        echo "Shell syntax error in: $script" >&2
        return 1
    }
}

# Validate DEBIAN_USER format (POSIX username rules).
check_username_format() {
    local user=$1
    [[ $user =~ ^[a-z_][a-z0-9_-]*$ ]] || {
        echo "Invalid DEBIAN_USER: $user" >&2
        return 1
    }
}

# Check that a file doesn't contain private key material.
check_no_private_key() {
    local file=$1
    if grep -Eq -- 'BEGIN [A-Z0-9 ]*PRIVATE KEY' "$file"; then
        echo "Private key material found in: $file" >&2
        echo "Add only your public key. Never commit a private key." >&2
        return 1
    fi
}

# Check that authorized_keys contains at least one valid public key.
check_authorized_keys_content() {
    local file=$1
    local key_pattern='(ssh-(ed25519|rsa|dss)|ecdsa-sha2-nistp(256|384|521)|sk-ssh-ed25519@openssh\.com|sk-ecdsa-sha2-nistp256@openssh\.com)[[:space:]]+[A-Za-z0-9+/]+=*'
    grep -Eq -- "$key_pattern" "$file" || {
        echo "No SSH public key found in: $file" >&2
        echo "Add the public keys you trust to $file; the file is used as-is." >&2
        return 1
    }
}

# Run all content validation checks.
check_content_all() {
    local preseed=$1
    local post_install=$2
    local authorized_keys=$3
    local user=$4

    check_preseed_syntax "$preseed" || return 1
    check_script_syntax "$post_install" || return 1
    check_username_format "$user" || return 1
    check_no_private_key "$preseed" || return 1
    check_no_private_key "$authorized_keys" || return 1
    check_authorized_keys_content "$authorized_keys" || return 1

    printf 'Preseed, key, and post-install script look good.\n'
}