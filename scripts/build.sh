#!/usr/bin/env bash
# Build a Debian netinst ISO that installs unattended from an initrd-embedded
# preseed. BIOS boot only (the isolinux menu).
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

"$script_dir/check.sh"
"$script_dir/clean.sh"
"$script_dir/fetch.sh" "$@"

iso_tree=$BUILD_DIR/iso
initrd=$iso_tree/install.amd/initrd.gz
isolinux=$iso_tree/isolinux

# 1. Unpack the ISO.
mkdir -p -- "$iso_tree"
xorriso -osirrox on -indev "$INPUT_ISO" -extract / "$iso_tree" >/dev/null
chmod -R u+w -- "$iso_tree"

[[ -f $initrd && -d $isolinux ]] || {
    echo "Not a Debian amd64 netinst ISO: $INPUT_ISO" >&2
    exit 1
}

# Original MD5 checksum will be invalidated later; removing early.
rm -f -- "$iso_tree/md5sum.txt"

# 2. Put preseed.cfg, post_install.sh, authorized_keys, and debian.env at the initrd root.
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
gzip -dc -- "$initrd" | (cd "$tmp" && cpio -idm --quiet --no-absolute-filenames)
cp -- "$POST_INSTALL" "$tmp/post_install.sh"
cp -- "$AUTHORIZED_KEYS" "$tmp/authorized_keys"

# define user to be created
sed "s/@DEBIAN_USER@/$DEBIAN_USER/g" "$PRESEED" > "$tmp/preseed.cfg"

# define user for `post_install.sh` to configure SSH and sudo
printf 'DEBIAN_USER=%s\n' "$DEBIAN_USER" > "$tmp/debian.env"
(cd "$tmp" && find . -print0 | cpio --null -o -H newc -R root:root --quiet) | gzip -9 > "$initrd"

# 3. Force "Automated install".
ticks=$(( BOOT_TIMEOUT * 10 ))
sed -i -E "s/^[[:space:]]*timeout[[:space:]]+[0-9]+/timeout $ticks/" "$isolinux/isolinux.cfg"

sed -i -E 's/^[[:space:]]*default[[:space:]]+vesamenu\.c32/default auto/' \
    "$isolinux/isolinux.cfg"

# 4. Rebuild the ISO.
out_dir=$(dirname -- "$OUTPUT_ISO")
mkdir -p -- "$out_dir"
tmp_iso=$out_dir/.$(basename -- "$OUTPUT_ISO").tmp
rm -f -- "$tmp_iso"
trap 'rm -rf -- "$tmp"; rm -f -- "$tmp_iso"' EXIT

xorriso -indev "$INPUT_ISO" -outdev "$tmp_iso" \
    -update_r "$iso_tree/isolinux" /isolinux \
    -update_r "$iso_tree" / \
    -boot_image any replay \
    -commit

mv -- "$tmp_iso" "$OUTPUT_ISO"
echo "Created $OUTPUT_ISO"

"$script_dir/clean.sh"
