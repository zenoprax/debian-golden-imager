#!/usr/bin/env bash
# Clean functions.

# Remove a directory tree safely.
clean_dir() {
    local dir=$1
    echo "Removing: $dir"
    rm -rf -- "$dir"
}

# Clean the unpacked ISO tree.
clean_unpack_tree() {
    clean_dir "$XORRISO_DIR"
}

# Clean build artifacts (ISO, QCOW2, Packer staging, rendered template).
clean_artifacts() {
    clean_dir "$PACKER_STAGING_DIR"
    clean_dir "$PACKER_HCL"
    clean_dir "$OUTPUT_ISO"
    clean_dir "$BUILD_DIR/$QCOW2_NAME"
    clean_dir "$XORRISO_DIR"
}

# Clean everything including downloaded sources.
clean_all() {
    clean_dir "$BUILD_DIR"
}