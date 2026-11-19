#!/bin/sh
# Runs inside the new system, as root, from preseed/late_command.
# The installer copies this file, authorized_keys, and debian.env to /root first.
set -e

. /root/debian.env

install -d -m 0700 -o "$DEBIAN_USER" -g "$DEBIAN_USER" "/home/$DEBIAN_USER/.ssh"
install -m 0600 -o "$DEBIAN_USER" -g "$DEBIAN_USER" /root/authorized_keys "/home/$DEBIAN_USER/.ssh/authorized_keys"

printf '%s\n' "$DEBIAN_USER ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/$DEBIAN_USER"
chmod 0440 "/etc/sudoers.d/$DEBIAN_USER"

rm -f -- /root/authorized_keys /root/debian.env /root/post_install.sh
