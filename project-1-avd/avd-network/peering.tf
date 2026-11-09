data "azurerm_virtual_network" "hub" {
  name                = "vnet-hub-lab-eus-001"
  resource_group_name = "rg-net-lab-eus-001"
}

resource "azurerm_virtual_network_peering" "avd_to_hub" {
  name                         = "peer-avd-to-hub"
  resource_group_name          = azurerm_resource_group.net.name
  virtual_network_name         = azurerm_virtual_network.avd.name
  remote_virtual_network_id    = data.azurerm_virtual_network.hub.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
}

resource "azurerm_virtual_network_peering" "hub_to_avd" {
  name                         = "peer-hub-to-avd"
  resource_group_name          = data.azurerm_virtual_network.hub.resource_group_name
  virtual_network_name         = data.azurerm_virtual_network.hub.name
  remote_virtual_network_id    = azurerm_virtual_network.avd.id
  allow_virtual_network_access = true
  allow_forwarded_traffic      = true
}