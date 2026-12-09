build {
  source "source.azure-arm.ubuntu" {
    name = "ubuntu-x86-64"

    temp_resource_group_name = var.build_temp_resource_group_name

    image_sku                         = var.base_image_sku
    vm_size                           = var.build_vm_size
    managed_image_name                = "${var.gallery_image_definition}-managed-${local.timestamp}"
    managed_image_resource_group_name = var.build_resource_group_name

    shared_image_gallery_destination {
      subscription        = var.gallery_subscription_id
      resource_group      = var.gallery_resource_group
      gallery_name        = var.gallery_name
      image_name          = var.gallery_image_definition
      image_version       = local.version_timestamp
      replication_regions = var.gallery_image_replication_regions
    }

    azure_tags = merge({
      GraphDB_Version  = var.graphdb_version
      CPU_Architecture = "x86-64"
      Build_Timestamp  = local.timestamp
    }, var.tags)
  }

  source "source.azure-arm.ubuntu" {
    name = "ubuntu-arm64"

    # Suffixed so it doesn't collide with the x86-64 build, which runs in parallel
    temp_resource_group_name = var.build_temp_resource_group_name == null ? null : "${var.build_temp_resource_group_name}-arm64"

    image_sku = var.base_image_sku_arm64
    vm_size   = var.build_vm_size_arm64
    # Azure managed images don't support Arm64, so the image is published directly to the gallery without a managed image

    shared_image_gallery_destination {
      subscription        = var.gallery_subscription_id
      resource_group      = var.gallery_resource_group
      gallery_name        = var.gallery_name
      image_name          = local.gallery_image_definition_arm64
      image_version       = local.version_timestamp
      replication_regions = var.gallery_image_replication_regions
    }

    azure_tags = merge({
      GraphDB_Version  = var.graphdb_version
      CPU_Architecture = "arm64"
      Build_Timestamp  = local.timestamp
    }, var.tags)
  }

  provisioner "file" {
    sources = [
      "./files/graphdb.env",
      "./files/graphdb.service",
      "./files/graphdb-cluster-proxy.env",
      "./files/graphdb-cluster-proxy.service",
      "./files/graphdb_backup"
    ]
    destination = "/var/tmp/"
  }

  provisioner "shell" {
    remote_folder = "/var/tmp"
    environment_vars = [
      "GRAPHDB_VERSION=${var.graphdb_version}",
    ]
    # On Ubuntu 25.10+ "sudo" is sudo-rs, which drops the caller env even with -E, so vars are passed as sudo arguments
    execute_command = "sudo {{ .Vars }} bash '{{ .Path }}'"
    scripts = [
      "./files/1-setup.sh",
      "./files/2-hardening.sh",
      "./files/3-install-graphdb.sh",
    ]
    max_retries = var.build_retries
  }

  provisioner "breakpoint" {
    disable = !var.build_breakpoint_enabled
    note    = "Paused for debugging — SSH in now"
  }

  # https://developer.hashicorp.com/packer/integrations/hashicorp/azure/latest/components/builder/arm#deprovision
  provisioner "shell" {
    remote_folder = "/var/tmp"
    # Vars are passed as sudo arguments, since sudo-rs ignores -E (see the provisioner above)
    execute_command = "chmod +x {{ .Path }}; sudo {{ .Vars }} sh '{{ .Path }}'"
    inline = [
      "/usr/sbin/waagent -force -deprovision && export HISTSIZE=0 && sync"
    ]
    inline_shebang = "/bin/sh -x"
  }

  post-processor "manifest" {
    # One manifest per build: parallel builds writing to the same manifest file overwrite each other's entries
    output = "${trimsuffix(var.manifest_path, ".json")}-${source.name}.json"
    custom_data = {
      graphdb_version = var.graphdb_version
    }
  }
}
