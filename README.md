# vagrant-dev-sys

Version 1.0.0

vagrant-dev-sys is a specialized Vagrant configuration to create and provision one or more virtual machines. It downloads and runs ansible-dev-sys on the target virtual machine.

Virtual machines are specified in a YAML file, `config.yml`, instead of in `Vagrantfile`. vagrant-dev-sys has strong defaults, so virtual machine entries in `config.yml` can be very small.

## Prerequisites

To use vagrant-dev-sys, you must have the following:

- VirtualBox installed.
    - VBoxManage.exe must be in the PATH.
- A DigitalOcean account and API token, if you are creating the virtual machine on DigitalOcean.
- Vagrant installed.

Once Vagrant is installed, please install the following Vagrant plugins:

```
vagrant-digitalocean
vagrant-disksize
vagrant-vbguest
vagrant_reboot_linux
```

## Usage

1. Copy `sample.config.yml` to `config.yml`. Edit `config.yml` to define your virtual machines.
1. Use the standard Vagrant commands ("status", "up", "ssh", "destroy") to manage your virtual machines.

## How it works

`Vagrantfile` reads the `config.yml` file. This file specifies the virtual machines to manage, and their parameters.
