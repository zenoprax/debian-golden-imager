#!/usr/bin/env bash
# Build phase orchestration.

# Run all build phases.
build_all() {
    build_unpack_iso || return 1
    build_inject_initrd || return 1
    build_configure_boot || return 1
    build_rebuild_iso || return 1
}