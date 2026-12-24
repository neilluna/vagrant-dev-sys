# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Creates and provisions development VMs on VirtualBox or DigitalOcean. This repo only bootstraps the VM; the actual development tooling is installed by the separate `ansible-dev-sys` repo, whose `dev-sys.sh` is run at the end of provisioning.

## Commands

There is no build, lint, or automated test setup. Changes are checked with:

```
bash -n provision.sh          # Syntax check
"/c/Program Files/Vagrant/embedded/mingw64/bin/ruby.exe" -c Vagrantfile  # Syntax check (Git Bash; ruby is not in the PATH)
vagrant validate              # Evaluates the Vagrantfile against config.yml
vagrant up <hostname>         # Create and provision a VM
vagrant provision <hostname>  # Re-run provisioning on a running VM
vagrant rsync <hostname>      # Re-sync synced_directories to the VM
```

If `config.yml` defines a DigitalOcean VM, `vagrant validate` calls the DigitalOcean API. A `Faraday::Error::ConnectionFailed` NameError from it is the `vagrant-digitalocean` plugin mishandling a connection failure (the real cause is further down the trace), not a Vagrantfile error.

VMs default to `autostart: false`, so a bare `vagrant up` skips them; name the VM explicitly. `vagrant up`, `provision`, and `destroy` act on the user's real VMs, and DigitalOcean VMs cost money.

Prerequisites: `VBoxManage.exe` in the PATH, and the Vagrant plugins `vagrant-digitalocean`, `vagrant-disksize`, `vagrant-vbguest`, and `vagrant_reboot_linux`.

## Configuration

All VM definitions come from `config.yml`, which is gitignored and can contain a DigitalOcean API token. Avoid reading it; use `sample.config.yml`, the reference for every setting.
When adding or changing a setting, update both the `Vagrantfile` and `sample.config.yml`, including its documented default.

## Architecture

The flow is `config.yml` → `Vagrantfile` (host) → environment variables → `provision.sh` (VM) → `dev-sys.sh` from ansible-dev-sys.

**Vagrantfile**: Everything lives in the `Vagrant_Dev_Sys` module. `configure` loops over `virtual_machines` and dispatches to `configure_virtualbox` or `configure_digitalocean`; both then call the shared `synced_directories` and `provision`.
- Read settings only through the typed `get_*` helpers. They raise errors prefixed with the hostname. A key that is present but has no value is an error, not a fallback to the default.
- The provider determines the VM user: `vagrant` for VirtualBox, `root` for DigitalOcean. It is passed as `DEV_SYS_USER` and `DEV_SYS_GROUP`.
- The default `/vagrant` share is disabled. Synced directories use one-way rsync, host to VM.

**provision.sh**: Meant to be safe to re-run; keep new steps idempotent.
- State is kept in `~/.dev-sys` in the dev-sys user's home directory: SSH keys, `installation-manifest.txt` (packages this script installed), and `scripts/`.
- Writes `scripts/ansible-dev-sys-vars.sh` and `scripts/bash-environment-vars.sh`, which save the directory, version, and "managed externally" settings for later use.
- Runs `dev-sys.sh` over SSH to 127.0.0.1 as the dev-sys user, passing the Ansible tags as arguments. It therefore does not inherit this script's environment; pass values through the vars scripts or arguments.
- `retry_if_fail` re-expands `${*}` unquoted, so it cannot take arguments that contain spaces.

**Developing ansible-dev-sys or bash-environment**: For either one, `dir` in `config.yml` points to a workspace already on the VM (normally put there by `synced_directories`) and marks it as managed externally. `version` selects a git branch or tag instead, and is ignored if `dir` is set. For ansible-dev-sys, if the `dir` path does not exist on the VM, `provision.sh` silently falls back to cloning from GitHub to get `dev-sys.sh`.

## Conventions

- LF line endings. `provision.sh` is indented with tabs; the `Vagrantfile` uses 2 spaces.
- The version number appears in both `README.md` and `SCRIPT_VERSION` in `provision.sh`. `CHANGELOG.md` follows Keep a Changelog.
- Commit messages are prefixed with the issue number, which also starts the branch name: `66 - Refactor` on `66-Refactor`.
