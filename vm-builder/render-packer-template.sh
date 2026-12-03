#!/usr/bin/env bash
# Render the Packer template with values from config/debian.env and the ISO checksum.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

if [[ ! -f $OUTPUT_ISO ]]; then
    echo "ISO not found: $OUTPUT_ISO" >&2
    echo "Build it first with 'mise run build-iso' (or use 'mise run build-all')." >&2
    exit 1
fi

iso_checksum="sha256:$(sha256sum -- "$OUTPUT_ISO" | awk '{print $1}')"

# Resolve the private key path; warn early but let Packer report the real error.
if [[ ! -r $SSH_PRIVATE_KEY_FILE ]]; then
    echo "Warning: SSH private key not readable: $SSH_PRIVATE_KEY_FILE" >&2
fi

hcl_dir=$(dirname -- "$PACKER_HCL")
mkdir -p -- "$hcl_dir" 2>/dev/null || {
    echo "Cannot create $hcl_dir." >&2
    exit 1
}
if [[ ! -w $hcl_dir ]]; then
    echo "Cannot write to $hcl_dir." >&2
    echo "If an earlier sudo build created it, run 'sudo chown -R \"$(id -u):$(id -g)\" build-*' and retry." >&2
    exit 1
fi

# Write beside the target and move it into place, so a stale file owned by
# another user does not block the render when the directory is writable.
tmp_hcl=$PACKER_HCL.tmp
trap 'rm -f -- "$tmp_hcl"' EXIT
sed \
    -e "s|{{ISO_PATH}}|$OUTPUT_ISO|g" \
    -e "s|{{ISO_CHECKSUM}}|$iso_checksum|g" \
    -e "s|{{SSH_PRIVATE_KEY_FILE}}|$SSH_PRIVATE_KEY_FILE|g" \
    -e "s|{{DEBIAN_USER}}|$DEBIAN_USER|g" \
    -e "s|{{QCOW2_NAME}}|$QCOW2_NAME|g" \
    -e "s|{{PACKER_STAGING_DIR}}|$PACKER_STAGING_DIR|g" \
    "$PACKER_TEMPLATE" > "$tmp_hcl"
mv -- "$tmp_hcl" "$PACKER_HCL"

echo "Rendered $PACKER_HCL:"
echo "  iso_path:              $OUTPUT_ISO"
echo "  iso_checksum:          $iso_checksum"
echo "  ssh_username:          $DEBIAN_USER"
echo "  ssh_private_key_file:  $SSH_PRIVATE_KEY_FILE"
echo "  vm_name:               $QCOW2_NAME"
echo "  output_directory:      $PACKER_STAGING_DIR"
