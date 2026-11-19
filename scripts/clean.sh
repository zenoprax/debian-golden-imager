#!/usr/bin/env bash
# Remove the unpacked ISO tree.
set -euo pipefail

script_dir=$(cd -- "$(dirname -- "$0")" && pwd)
cd -- "$script_dir/.."
. ./config/debian.env

echo "Removing temporary build directory: $BUILD_DIR"
rm -rf -- "$BUILD_DIR"
