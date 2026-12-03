#!/usr/bin/env bash
# Check phase orchestration.

# Run all check phases.
check_all() {
    check_commands xorriso cpio gzip find sed mktemp curl sha256sum || return 1
    check_root_access || return 1
    check_dir_writable "$BUILD_DIR" || return 1
    check_files_readable "$PRESEED" "$POST_INSTALL" "$AUTHORIZED_KEYS" || return 1
    check_content_all "$PRESEED" "$POST_INSTALL" "$AUTHORIZED_KEYS" "$DEBIAN_USER" || return 1
}
