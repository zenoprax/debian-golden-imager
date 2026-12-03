#!/usr/bin/env bash
# Dependency checking functions.

# Check that a single command is available.
check_command() {
    local cmd=$1
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "Missing dependency: $cmd" >&2
        return 1
    }
}

# Check multiple commands.
check_commands() {
    for cmd in "$@"; do
        check_command "$cmd" || return 1
    done
}

# Check that we have root access (directly or via sudo).
check_root_access() {
    if (( EUID != 0 )) && ! command -v sudo >/dev/null 2>&1; then
        echo "Missing dependency: sudo (needed for initrd extract and repack)" >&2
        return 1
    fi
}

# Check that a directory exists and is writable.
check_dir_writable() {
    local dir=$1
    if [[ -e $dir && ! -w $dir ]]; then
        echo "Cannot write to $dir (root-owned from a previous sudo build)." >&2
        echo "Run 'sudo chown -R \"$(id -u):$(id -g)\" build-*' and retry." >&2
        return 1
    fi
}

# Check that a file exists and is readable.
check_file_readable() {
    local file=$1
    [[ -r $file ]] || {
        echo "Cannot read: $file" >&2
        return 1
    }
}

# Check multiple files are readable.
check_files_readable() {
    for file in "$@"; do
        check_file_readable "$file" || return 1
    done
}