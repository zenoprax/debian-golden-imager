#!/usr/bin/env bash
# Initrd injection functions.

# Build the command array for privileged execution (sudo or empty if root).
build_privileged_cmd() {
    if (( EUID == 0 )); then
        privileged=()
    else
        command -v sudo >/dev/null 2>&1 || {
            echo "The initrd extract and repack need root: run as root or install sudo." >&2
            return 1
        }
        privileged=(sudo)
    fi
}

# Inject files into initrd and repack.
# This runs through sudo because the initrd contains device nodes (dev/console, dev/null)
# and the repack needs root-owned entries.
build_inject_initrd() {
    local tmp owner
    tmp=$(mktemp -d)
    owner=$(id -u):$(id -g)

    build_privileged_cmd || return 1

    "${privileged[@]}" bash -c '
set -euo pipefail
initrd=$1
tmp=$2
post_install=$3
authorized_keys=$4
preseed=$5
user=$6
owner=$7

gzip -dc -- "$initrd" | (cd "$tmp" && cpio -idm --quiet --no-absolute-filenames)

# Define user to be created, and for post_install.sh to configure SSH and sudo.
cp -- "$post_install" "$tmp/post_install.sh"
cp -- "$authorized_keys" "$tmp/authorized_keys"
sed "s/@DEBIAN_USER@/$user/g" "$preseed" > "$tmp/preseed.cfg"
printf "DEBIAN_USER=%s\n" "$user" > "$tmp/debian.env"

(cd "$tmp" && find . -print0 | cpio --null -o -H newc -R root:root --quiet) | gzip -9 > "$initrd"

# Return the scratch tree to the invoking user; the initrd itself stays as is.
chown -R -- "$owner" "$tmp"
' _ "$initrd" "$tmp" "$POST_INSTALL" "$AUTHORIZED_KEYS" "$PRESEED" "$DEBIAN_USER" "$owner"

    # Cleanup temp dir (chown already done above, so no sudo needed)
    rm -rf -- "$tmp" || true
}