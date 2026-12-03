#!/usr/bin/env bash
# ISO unpack functions.

# Unpack the source ISO into the working tree.
build_unpack_iso() {
    iso_tree=$XORRISO_DIR
    initrd=$iso_tree/install.amd/initrd.gz
    isolinux=$iso_tree/isolinux

    mkdir -p -- "$iso_tree"
    xorriso -osirrox on -indev "$INPUT_ISO" -extract / "$iso_tree" >/dev/null
    chmod -R u+w -- "$iso_tree"

    [[ -f $initrd && -d $isolinux ]] || {
        echo "Not a Debian amd64 netinst ISO: $INPUT_ISO" >&2
        return 1
    }

    rm -f -- "$iso_tree/md5sum.txt"
}