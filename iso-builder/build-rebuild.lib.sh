#!/usr/bin/env bash
# ISO rebuild functions.

# Rebuild the ISO with the modified tree.
build_rebuild_iso() {
    local out_dir tmp_iso
    out_dir=$(dirname -- "$OUTPUT_ISO")
    mkdir -p -- "$out_dir"
    tmp_iso=$out_dir/.$(basename -- "$OUTPUT_ISO").tmp
    rm -f -- "$tmp_iso"

    xorriso -indev "$ISO_FILE" -outdev "$tmp_iso" \
        -update_r "$XORRISO_DIR/isolinux" /isolinux \
        -update_r "$XORRISO_DIR" / \
        -boot_image any replay \
        -commit

    mv -- "$tmp_iso" "$OUTPUT_ISO"
    echo "Created $OUTPUT_ISO"
}
