#!/usr/bin/env bash

# This script creates the Azure Shared Image Gallery (SIG) image definitions (x86-64 and arm64) required by the Packer build.
# It checks for a variables file, extracts the necessary parameters, creates the image definitions with the Azure CLI
# and waits for their creation to complete.

set -euo pipefail

# Required when running the script on Windows
alias az=az.cmd || true

# Specify the path to the variables file
variables_file="variables.pkrvars.hcl"

# Check if the file exists
if ! [ -f "$variables_file" ]; then
  echo "The variables file $variables_file does not exist."
  exit 1
fi

# Extracts the value of a variable from the variables_file, e.g. get_var graphdb_version
get_var() {
  grep -E "^[[:space:]]*$1[[:space:]]*=" "$variables_file" | cut -d '"' -f 2 || true
}

# Extracts required variables from the variables_file
gallery_subscription_id=$(get_var gallery_subscription_id)
echo "Subscription ID: $gallery_subscription_id"

gallery_image_definition=$(get_var gallery_image_definition)
echo "Image definition name (x86-64): $gallery_image_definition"

graphdb_version=$(get_var graphdb_version)
echo "GraphDB version: $graphdb_version"

gallery_resource_group=$(get_var gallery_resource_group)
echo "Resource group: $gallery_resource_group"

gallery_name=$(get_var gallery_name)
echo "Gallery: $gallery_name"

# Checks if any of the required variables is empty
if [ -z "$gallery_image_definition" ] || [ -z "$graphdb_version" ] || [ -z "$gallery_resource_group" ] || [ -z "$gallery_name" ] || [ -z "$gallery_subscription_id" ]; then
  echo "One or more required variables are not defined in $variables_file."
  exit 1
fi

# Optional, defaults to <graphdb_version>-arm64 same as in the Packer configuration
gallery_image_definition_arm64=$(get_var gallery_image_definition_arm64)
gallery_image_definition_arm64=${gallery_image_definition_arm64:-"${graphdb_version}-arm64"}
echo "Image definition name (arm64): $gallery_image_definition_arm64"

# Creates a SIG image definition for the given architecture and waits for its creation
# Arguments: <image definition name> <architecture: x64 or Arm64> <sku>
create_image_definition() {
  local image_definition=$1
  local architecture=$2
  local sku=$3

  # Azure rejects a repeated create that changes the definition's settings, e.g. definitions created before
  # Trusted Launch support was added, so existing definitions are left as they are
  if az sig image-definition show \
    --subscription "$gallery_subscription_id" \
    --resource-group "$gallery_resource_group" \
    --gallery-name "$gallery_name" \
    --gallery-image-definition "$image_definition" >/dev/null 2>&1; then
    echo "SIG image definition $image_definition already exists, skipping"
    return
  fi

  echo "Creating SIG image definition $image_definition ($architecture)"
  az sig image-definition create \
    --subscription "$gallery_subscription_id" \
    --resource-group "$gallery_resource_group" \
    --gallery-name "$gallery_name" \
    --gallery-image-definition "$image_definition" \
    --publisher Ontotext \
    --offer GraphDB \
    --sku "$sku" \
    --os-type Linux \
    --architecture "$architecture" \
    --hyper-v-generation V2 \
    --features SecurityType=TrustedLaunchSupported \
    --minimum-cpu-core 4 \
    --maximum-cpu-core 64 \
    --minimum-memory 4 \
    --maximum-memory 128

  echo "Waiting for the SIG image definition $image_definition creation to complete"
  az sig image-definition wait \
    --subscription "$gallery_subscription_id" \
    --resource-group "$gallery_resource_group" \
    --gallery-name "$gallery_name" \
    --gallery-image-definition "$image_definition" \
    --created
  echo "SUCCESS: SIG image definition $image_definition created"
}

create_image_definition "$gallery_image_definition" x64 "$graphdb_version"
# The publisher/offer/sku combination must be unique within the gallery
create_image_definition "$gallery_image_definition_arm64" Arm64 "${graphdb_version}-arm64"
