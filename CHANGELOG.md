# Packer Template Changelog

All notable changes to the Packer template for creating GraphDB Azure VM images will be documented in this file.

## 3.0.0

### Breaking changes

- A plain `packer build` now builds both an x86-64 and an arm64 image. Each architecture is a separate build (`azure-arm.ubuntu-x86-64` and `azure-arm.ubuntu-arm64`)
- The manifest post-processor now writes one file per build: `manifest_path` with the build name appended (e.g. `manifest-ubuntu-x86-64.json` and `manifest-ubuntu-arm64.json`). Parallel builds writing to a single file overwrite each other's entries

### Changes

- Added variables for the arm64 build: `build_vm_size_arm64` (default `Standard_D2ps_v6`), `base_image_sku_arm64` (default `server-arm64`) and `gallery_image_definition_arm64` (default `<graphdb_version>-arm64`)
- [create_image_definition.sh](create_image_definition.sh) now creates both the x86-64 and arm64 image definitions with Trusted Launch support (`SecurityType=TrustedLaunchSupported`) and skips definitions that already exist
- The arm64 image is published directly to the gallery without an intermediate managed image, since Azure managed images don't support Arm64. Its manifest has no `ManagedImageName`, `ManagedImageId`, `ManagedImageResourceGroupName` or `ManagedImageLocation`. `ManagedImageSharedImageGalleryId` (the gallery image version ID) is present for both architectures, so use it to look up the published image
- The arm64 build appends `-arm64` to `build_temp_resource_group_name` so the parallel builds don't share a temporary resource group
- The deprovision step passes its environment variables as `sudo` arguments instead of using `sudo -E`, which `sudo-rs` ignores

### Upgrading from 2.x

1. Create the arm64 image definition by running `./create_image_definition.sh`. It skips the definitions that already exist.
2. Make sure the subscription has Arm64 vCPU quota (Dpsv6 family by default) in `build_location`: `az vm list-usage --location <build_location> -o table`
3. If you read the manifest file, read `manifest-ubuntu-x86-64.json` and `manifest-ubuntu-arm64.json` instead of `manifest.json`

To keep building only the x86-64 image, skip steps 1 and 2 and run `packer build -only="azure-arm.ubuntu-x86-64" -var-file="variables.pkrvars.hcl" .`

## 2.1.0

- Updated the GraphDB cluster proxy service to use an env file similar to the main GraphDB service
- Added manifest post-processor to create a manifest JSON with the gallery image version IDs
- Renamed the pkr.hcl files to follow a naming convention closer to Terraform
- Added retry count variable for the build provisioner
- Added a security hardening script that disables modules susceptible to attacks (copy fail, dirty flag)
- Separated the shell scripts to be in stages (setup, hardening, graphdb)
- Updated the base image to Ubuntu 26.04 LTS (`ubuntu-26_04-lts`)
- Updated Java version to temurin-25-jdk
- Pass the provisioner environment variables as `sudo` arguments, since `sudo-rs` on Ubuntu 25.10+ drops the caller environment even with `-E`
- Moved provisioned files, provisioner scripts and the GraphDB distribution download from `/tmp` to `/var/tmp`
- Made the GraphDB user creation idempotent by skipping it when the `graphdb` user already exists

## 2.0.0

- Removed Telegraf from the VM image

## 1.4.0

- Updated Ubuntu version to 24.04 LTS
- Updated Java version to temurin-21-jdk
- Updated `github.com/hashicorp/azure` to 2.3.0

## 1.3.0

- GDB-11622 Disabled GDB JS plugin by default

## 1.2.2

- Disabled the GraphDB JS plugin by default (GDB-11622)

## 1.2.1

- Fixed the get `NODE_STATE` step in the `graphdb_backup` script.

## 1.2.0

### Changes

- The `gallery_subscription_id` is now a required variable instead of defaulting to `subscription_id`.

### Fixes

- Fixed [create_image_definition.sh](create_image_definition.sh) to use `gallery_subscription_id`

## 1.1.0

- Installed Azure CLI
- Removed features preventing build with Standard_B1ls VM.
- Fixed create_image_definition.sh
- Added subscription as an attribute in the [create_image_definition.sh](create_image_definition.sh) helper script.
- Added installation of Telegraf.
- Added provisioning of GraphDB backup script.
- Added keepalive and file max size settings.
- Improved logging of the GraphDB install script.
- Added proper prefixes to the variable names in variables.pck.hcl
- Grouped variables by usage in variables.pck.hcl
- Added new variables in variables.pck.hcl
  - `tags` - Additional tags to apply to the build resources
  - `build_temp_resource_group_name` - Name of the temporary resource group created by Packer during the build
  - `build_resource_group_name` - Name of a resource group to be used by Packer during the build
  - `gallery_subscription_id` - ID of the subscription where the Shared Image Gallery is located
- Updated [create_image_definition.sh](create_image_definition.sh) to just create the definition and to skip invoking `packer build`

## 1.0.0

- Initial release of the Packer template.
- Added configuration to create GraphDB VM image on Azure.
- Added basic provisioning with installation scripts.
- Added README.md with usage instructions.
- Added CONTRIBUTING.md
- Added CHANGELOG.md
