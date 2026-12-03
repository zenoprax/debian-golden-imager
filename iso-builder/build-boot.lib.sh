#!/usr/bin/env bash
# Boot menu configuration functions.

# Configure the isolinux boot menu for automated install.
build_configure_boot() {
    local iso_tree=$XORRISO_DIR
    local isolinux=$iso_tree/isolinux

    local ticks=$(( BOOT_TIMEOUT * 10 ))
    sed -i -E "s/^[[:space:]]*timeout[[:space:]]+[0-9]+/timeout $ticks/" "$isolinux/isolinux.cfg"
    sed -i -E 's/^[[:space:]]*default[[:space:]]+vesamenu\.c32/default auto/' \
        "$isolinux/isolinux.cfg"
}