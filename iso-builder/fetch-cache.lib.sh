#!/usr/bin/env bash
# Download and caching functions.

# Download a file with retries.
fetch_download() {
    local url=$1 dest=$2
    echo "Downloading $url"
    curl -fL --retry 3 --output "$dest" "$url"
}

# Ensure a file is cached locally, downloading if necessary.
fetch_ensure_cached() {
    local url=$1 dest=$2
    local name=$(basename -- "$dest")

    if [[ -r $dest ]]; then
        echo "Using cached $dest"
        return 0
    fi

    mkdir -p -- "$(dirname -- "$dest")" || return 1
    fetch_download "$url" "$_fetch_tmp/$name" || return 1
    mv -- "$_fetch_tmp/$name" "$dest" || return 1
}

# Create a temporary directory for fetch operations.
fetch_mktemp() {
    _fetch_tmp=$(mktemp -d)
    trap 'rm -rf -- "$_fetch_tmp"' EXIT
}

# Ensure the source directory exists.
fetch_ensure_src_dir() {
    mkdir -p -- "$ISO_SRC_DIR"
}