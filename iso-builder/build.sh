#!/usr/bin/env bash
# Build a Debian netinst ISO that installs unattended from an initrd-embedded
# preseed. BIOS boot only (the isolinux menu).
# This is the orchestrator script; actual work is in the *.lib.sh files.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

# Load library functions (statically sourced; entrypoint controls load order).
. "$script_dir/check-deps.lib.sh"
. "$script_dir/check-content.lib.sh"
. "$script_dir/check.lib.sh"
. "$script_dir/clean.lib.sh"
. "$script_dir/fetch-cache.lib.sh"
. "$script_dir/fetch-verify.lib.sh"
. "$script_dir/fetch.lib.sh"
. "$script_dir/build-unpack.lib.sh"
. "$script_dir/build-initrd.lib.sh"
. "$script_dir/build-boot.lib.sh"
. "$script_dir/build-rebuild.lib.sh"
. "$script_dir/build.lib.sh"

# --- Workflow -----------------------------------------------------------------

echo "=== Check phase ==="
check_all || exit 1

echo "=== Clean phase (pre-build) ==="
clean_unpack_tree

echo "=== Fetch phase ==="
fetch_all "$@" || exit 1

echo "=== Build phase ==="
build_all || exit 1

echo "=== Clean phase (post-build) ==="
clean_unpack_tree