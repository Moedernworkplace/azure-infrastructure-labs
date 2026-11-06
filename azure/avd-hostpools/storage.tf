resource "azurerm_storage_account" "profiles" {
  name                     = "stfslogixlabeus001mi"
  resource_group_name      = data.azurerm_resource_group.avd.name
  location                 = data.azurerm_resource_group.avd.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"
  tags = {
    env      = "lab"
    workload = "avd"
  }

  azure_files_authentication {
    directory_type = "AADKERB"
  }
}
resource "azurerm_storage_share" "profiles" {
  name               = "fslogix-profiles"
  storage_account_id = azurerm_storage_account.profiles.id
  quota              = 20
}
resource "azurerm_role_assignment" "profile_share_user" {
  scope                = azurerm_storage_account.profiles.id
  role_definition_name = "Storage File Data SMB Share Contributor"
  principal_id         = var.avd_user_object_id
}