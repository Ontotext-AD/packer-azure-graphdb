locals {
  timestamp = regex_replace(timestamp(), "[- TZ:]", "")
  # See https://github.com/hashicorp/packer-plugin-azure/issues/65
  version_timestamp = formatdate("YYYY.MM.DD", timestamp())

  gallery_image_definition_arm64 = coalesce(var.gallery_image_definition_arm64, "${var.graphdb_version}-arm64")
}

# Common settings for all architectures.
# Architecture specific settings (base image SKU, VM size, gallery image definition) are set in build.pkr.hcl
source azure-arm ubuntu {
  use_azure_cli_auth = var.use_azure_cli_auth
  client_id          = var.client_id
  client_secret      = var.client_secret
  subscription_id    = var.subscription_id
  tenant_id          = var.tenant_id

  location                  = var.build_location
  build_resource_group_name = var.build_resource_group_name

  image_offer     = var.base_image_offer
  image_publisher = var.base_image_publisher

  shared_image_gallery_replica_count               = var.gallery_image_replica_count
  shared_gallery_image_version_exclude_from_latest = var.gallery_image_version_exclude_from_latest

  communicator                 = "ssh"
  ssh_clear_authorized_keys    = true
  os_type                      = var.build_os_type
  os_disk_size_gb              = var.build_os_disk_size_gb
  allowed_inbound_ip_addresses = var.build_allowed_inbound_ip_addresses
}
