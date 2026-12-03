# debian-golden-imager

A unified builder for Debian unattended-install ISOs and golden QCOW2 images, with integrated test VM management.

## Overview

This project combines two workflows:

1. **ISO builder** — Creates a Debian netinst ISO with an initrd-embedded preseed for a fully unattended install on bare metal or in a VM.
   The output is the *autoinstaller* ISO.
2. **VM builder** — Uses Packer to turn the autoinstaller ISO into a *golden* QCOW2 image, then Ansible to launch a test VM from it.

Both workflows share `config/debian.env` and a versioned `build-<version>/` tree.
Run them independently or chain them together.

You can customize the base image however you prefer by using `./iso-builder/post_install.sh` as the entrypoint.
This script is invoked after the initial installation but before the creation of the QCOW2.

## Prerequisites

This project uses `mise` to install the pinned `packer`, `uv`, and `ansible-core` and provide task runners.
You can bypass this by installing the tools yourself and inspecting the commands in `mise.toml`.

### ISO build

- `xorriso`, `curl`, `gnupg`, `gzip`, `cpio`, `sha256sum`, `find`, `sed`, `mktemp`
- `sudo`, used only for the initrd extract and repack; the rest runs as your user

### VM build and test

- `community.libvirt` from `vm-builder/requirements.yml`, installed by `mise run start-vm`
- Packer's QEMU plugin, installed by `packer init`
- QEMU/KVM, libvirt client tools, `virt-install`, `qemu-img`, `passt`
- `virt-viewer` is optional, for a graphical console

## Quick start

Once you have the cloned the repo and have installed necessary programs described above you can invoke the following commands from within the project root:

```bash
# 1. Install the pinned tools
mise trust
mise install

# 2. Supply at least one public key you trust and set the matching private key
cat ~/.ssh/id_ed25519.pub > config/authorized_keys
SSH_PRIVATE_KEY_FILE="$HOME/.ssh/id_ed25519"

# 3. Build the ISO and the QCOW2 image
mise run build-all

# 4. Start and connect to the VM using the default username and port
mise run start-vm
ssh -i $SSH_PRIVATE_KEY_FILE -p 2222 ansible@localhost
```

## Security notes

- The ISO embeds the non-root username and the public keys from `config/authorized_keys`.
- Root password login and root SSH login are disabled.
- Root access is only via `sudo` from the configured user.
- The source ISO checksum is verified against Debian's signed SHA256SUMS.
- Private keys never leave your machine; never commit them.

## Configuration

Override any of the following at runtime via environment variables.

| Variable               | Default                                                    | Description                |
| ---------------------- | ---------------------------------------------------------- | -------------------------- |
| `DEB_VERSION`          | `13.0.0`                                                   | Debian release version     |
| `BUILD_DIR`            | `build-13.0.0`                                             | Versioned output directory |
| `ISO_SRC_DIR`          | `build-13.0.0/iso-src`                                     | ISO and verification data  |
| `XORRISO_DIR`          | `build-13.0.0/.xorriso`                                    | Unpacked ISO work tree     |
| `SKIP_SIGNING`         | `false`                                                    | Skip GPG signature verify  |
| `DEBIAN_USER`          | `ansible`                                                  | Non-root user in the image |
| `SSH_PRIVATE_KEY_FILE` | `~/.ssh/id_ed25519_ansible`                                | Packer/Ansible SSH key     |
| `ANSIBLE_PLAYBOOK`     | `vm-builder/test-vm.yml`                                   | Ansible playbook for test  |
| `VM_NAME`              | `debian-13.0.0-amd64-golden-test`                          | Test VM name               |
| `SSH_HOST_PORT`        | `2222`                                                     | Host port for guest SSH    |

The remaining variables in `config/debian.env` are either derived from the above, hardcoded paths, or internal constants (e.g., `DEB_ARCH=amd64`, `DEB_ISO_TYPE=netinst`, `BOOT_TIMEOUT=5`).

### SSH keys

Add at least one valid public key to `config/authorized_keys` before building; `mise run build-iso` rejects private key material, malformed files, and an empty file.
The ISO build copies it into the initrd, and `post_install.sh` installs it as the non-root user's `~/.ssh/authorized_keys`.

Packer and Ansible need the matching private key (default location: `~/.ssh/id_ed25519_ansible`).
Override that path in `config/debian.env`.

## Tasks

`mise.toml` pins the toolchain and defines every task.
Run `mise tasks` to list them and `mise run <task>` to execute one.

| Task          | Description                          | Notes                             |
| ------------- | ------------------------------------ | --------------------------------- |
| `build-iso`   | Build the autoinstaller ISO          | sudo for the initrd step          |
| `build-qcow2` | Build the golden QCOW2               | Needs the ISO                     |
| `build-all`   | Build the ISO, then the QCOW2        | `build-iso`, then `build-qcow2`   |
| `start-vm`    | Start the test VM from the QCOW2     | Needs the QCOW2                   |
| `stop-vm`     | Stop the test VM gracefully          |                                   |
| `expunge-vm`  | Erase all traces of the test VM      |                                   |
| `clean`       | Remove built images and unpack tree  | Keeps `iso-src/`                  |
| `clean-all`   | Remove the versioned build directory | Deletes `build-*`                 |

## Workflow details

### ISO build (`mise run build-iso`)

1. Validates the tools, preseed, post-install script, `DEBIAN_USER`, and `authorized_keys`.
2. Downloads and caches the ISO, checksums, signature, and key and verifies them.
3. Unpacks the ISO, injects the preseed, post-install script, and `authorized_keys` into the initrd, and then rebuilds the ISO.

The initrd step runs through `sudo` because the archive contains device nodes (`dev/console`, `dev/null`).
The rest of the build runs as your user, so the build directory stays writable for `build-qcow2`.

Example output: `build-13.0.0/debian-13.0.0-amd64-autoinstaller.iso`

The ISO boots directly into the "Automated install" entry, installs unattended, and configures SSH and sudo for `DEBIAN_USER`.

### QCOW2 build (`mise run build-qcow2`)

Requires a previously built ISO.
Run `mise run build-iso` first, or use `mise run build-all` to chain both.

1. `vm-builder/render-packer-template.sh` renders `build-13.0.0/debian.pkr.hcl` with the ISO checksum.
2. `packer build` boots the ISO in QEMU, waits for SSH, shuts down, and writes the QCOW2 into `build-13.0.0/`.

Example output: `build-13.0.0/debian-13.0.0-amd64-golden.qcow2`

### Test VM (`mise run start-vm`)

This is optional.
The QCOW2 will only complete successfully if SSH access was established.
The "Test VM" is provided as functional demonstration for further integration with Ansible and testing with Molecule.

1. Installs the collections pinned in `vm-builder/requirements.yml`.
2. Copies the golden QCOW2 to `~/.local/share/libvirt/images/`.
3. Creates a qcow2 overlay for the test VM.
4. Defines and starts the libvirt guest using `qemu:///session`, so no sudo is needed.
5. Forwards host port 2222 to guest SSH with `passt`.
6. Waits for SSH.

If invoked as `VM_NAME=deb-autotest mise run start-vm` and (if using SSH, with `$SSH_PRIVATE_KEY_FILE` set) you can connect via:

- SSH: `ssh -i $SSH_PRIVATE_KEY_FILE -p 2222 ansible@localhost`
- Console: `virsh -c qemu:///session console deb-autotest`
- GUI: `virt-viewer -c qemu:///session deb-autotest`

The golden QCOW2 is never modified; the overlay `$VM_NAME.qcow2` is the mutable layer.
Run `mise run stop-vm` then `mise run expunge-vm` to remove it, then start again with a new `VM_NAME`.

## Directory structure

```
.
├── config/
│   ├── debian.env                 # shared configuration
│   └── authorized_keys            # trusted public keys (gitignored)
├── iso-builder/
│   ├── build.sh                   # orchestrator
│   ├── check.lib.sh               # check orchestration
│   ├── check-deps.lib.sh          # dependency & privilege checks
│   ├── check-content.lib.sh       # content validation (preseed, keys, scripts)
│   ├── clean.lib.sh               # clean functions (unpack tree, artifacts, all)
│   ├── fetch.lib.sh               # fetch orchestration
│   ├── fetch-cache.lib.sh         # download & caching
│   ├── fetch-verify.lib.sh        # GPG signature & checksum verification
│   ├── build.lib.sh               # build orchestration
│   ├── build-unpack.lib.sh        # ISO unpack
│   ├── build-initrd.lib.sh        # initrd inject & repack
│   ├── build-boot.lib.sh          # isolinux boot config
│   ├── build-rebuild.lib.sh       # ISO rebuild with xorriso
│   ├── preseed.cfg                # preseed template
│   └── post_install.sh            # runs in the installed system
├── vm-builder/
│   ├── render-packer-template.sh
│   ├── debian.pkr.hcl.template
│   ├── requirements.yml           # Ansible collection pins
│   └── test-vm.yml                # Packer + Ansible test VM
└── build-13.0.0/                  # generated (gitignored)
    ├── iso-src/                   # ISO, SHA256SUMS, signature, signing key
    ├── .xorriso/                  # transient unpack tree
    ├── .packer/                   # transient Packer staging
    ├── debian.pkr.hcl             # rendered Packer template
    ├── debian-13.0.0-amd64-autoinstaller.iso
    └── debian-13.0.0-amd64-golden.qcow2
```

Each Debian version gets its own `build-<version>/` directory, so multiple versions can coexist.

## Troubleshooting

### SSH

Ensure `config/authorized_keys` contains at least one valid public key and no private key block.
Ensure that `SSH_PRIVATE_KEY_FILE` has been set correctly.

### Checksum mismatch

Delete the versioned source directory and re-run to force a fresh download:

```bash
rm -rf build-13.0.0/iso-src
mise run build-iso
```

### Signature verification failed

Treat it as a security risk.
Verify the ISO manually or delete the versioned source directory and retry.

### Packer ISO checksum mismatch

Run `./vm-builder/render-packer-template.sh` to inspect the rendered template.
Make sure `mise run build-iso` completed first.

### Test VM will not start

- Ensure `passt` is installed.
- Check `virsh -c qemu:///session list --all`.
- Run `mise run stop-vm`, then `mise run expunge-vm`, then `mise run start-vm` again.
