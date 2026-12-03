#!/usr/bin/env bash
# Fetch phase orchestration.

# Main fetch orchestration.
fetch_all() {
    local skip_signing=$SKIP_SIGNING
    local args=("$@")
    while ((${#args[@]})); do
        case ${args[0]} in
            --skip-signing) skip_signing=true ;;
            *) echo "Unknown option: ${args[0]}" >&2; return 2 ;;
        esac
        args=("${args[@]:1}")
    done

    check_commands curl sha256sum || return 1

    for name in ISO_URL CHECKSUM_URL SIGNATURE_URL SIGNING_KEY_URL; do
        [[ -n ${!name} ]] || { echo "$name is not set" >&2; return 1; }
    done

    fetch_mktemp
    fetch_ensure_src_dir

    fetch_ensure_cached "$CHECKSUM_URL" "$CHECKSUM_FILE" || {
        echo "Could not retrieve the checksum from $CHECKSUM_URL" >&2
        return 1
    }

    if [[ $skip_signing != true ]]; then
        if fetch_verify_signature; then
            echo "Verified signature for $CHECKSUM_FILE"
        else
            local status=$?
            if (( status == 1 )); then
                return 1
            fi
            fetch_confirm_proceed || return 1
        fi
    else
        echo "Skipping signature verification"
    fi

    fetch_ensure_cached "$ISO_URL" "$INPUT_ISO" || {
        echo "Could not retrieve the ISO from $ISO_URL" >&2
        return 1
    }

    fetch_verify_checksum || return 1
}