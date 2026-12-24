# vagrant-dev-sys

Version 1.0.0

Create and provision one or more development system virtual machines using Vagrant and ansible-dev-sys.

The vagrant-dev-sys provisioning script downloads and runs ansible-dev-sys's dev-sys.sh script. See ansible-dev-sys for more details.

## Prerequisites

To use vagrant-dev-sys, you must have the following:

- VirtualBox installed.
    - VBoxManage.exe must be in the PATH.
- A DigitalOcean account and API token, if you are creating the VM on DigitalOcean.
- Vagrant installed.

Once Vagrant is installed, please install the following Vagrant plugins:

```
vagrant-digitalocean
vagrant-disksize
vagrant-vbguest
vagrant_reboot_linux
```

## Use:

1. Copy `sample.config.yml` to `config.yml`. Edit `config.yml` with your parameters.
1. Use the standard Vagrant commands ("status", "up", "ssh", "destroy") to manage your VMs.
