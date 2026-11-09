resource "azurerm_private_dns_zone" "file" {
  name                = "privatelink.file.core.windows.net"
  resource_group_name = data.azurerm_resource_group.avd.name

  tags = {
    env      = "lab"
    workload = "avd"
  }
}

data "azurerm_virtual_network" "avd" {
  name                = "vnet-avd-lab-eus-001"
  resource_group_name = "rg-avd-net-lab-eus-001"
}
resource "azurerm_private_dns_zone_virtual_network_link" "file" {
  name                  = "link-avd-lab-eus-001"
  resource_group_name   = data.azurerm_resource_group.avd.name
  private_dns_zone_name = azurerm_private_dns_zone.file.name
  virtual_network_id    = data.azurerm_virtual_network.avd.id
}
resource "azurerm_private_endpoint" "file" {
  name                = "pe-stfslogix-lab-eus-001"
  location            = data.azurerm_resource_group.avd.location
  resource_group_name = data.azurerm_resource_group.avd.name
  subnet_id           = data.azurerm_subnet.avd.id

  private_service_connection {
    name                           = "psc-stfslogix-file-lab-eus-001"
    private_connection_resource_id = azurerm_storage_account.profiles.id
    subresource_names              = ["file"]
    is_manual_connection           = false
  }

  private_dns_zone_group {
    name                 = "dnszg-file"
    private_dns_zone_ids = [azurerm_private_dns_zone.file.id]
  }
  

  tags = {
    env      = "lab"
    workload = "avd"
  }
}