locals {
  tags = { env = "lab", workload = "avd" }
}

resource "azurerm_resource_group" "net" {
  name     = "rg-avd-net-lab-eus-001"
  location = "eastus"
  tags     = local.tags
}

resource "azurerm_virtual_network" "avd" {
  name                = "vnet-avd-lab-eus-001"
  location            = azurerm_resource_group.net.location
  resource_group_name = azurerm_resource_group.net.name
  address_space       = ["10.30.0.0/16"]
  tags                = local.tags
}

resource "azurerm_subnet" "avd" {
  name                            = "snet-avd-lab-eus-001"
  resource_group_name             = azurerm_resource_group.net.name
  virtual_network_name            = azurerm_virtual_network.avd.name
  address_prefixes                = ["10.30.1.0/24"]
  default_outbound_access_enabled = false
}

resource "azurerm_public_ip" "nat" {
  name                = "pip-natgw-avd-lab-eus-001"
  location            = azurerm_resource_group.net.location
  resource_group_name = azurerm_resource_group.net.name
  allocation_method   = "Static"
  sku                 = "Standard"
  tags                = local.tags
}

resource "azurerm_nat_gateway" "avd" {
  name                    = "natgw-avd-lab-eus-001"
  location                = azurerm_resource_group.net.location
  resource_group_name     = azurerm_resource_group.net.name
  sku_name                = "Standard"
  idle_timeout_in_minutes = 10
  tags                    = local.tags
}

resource "azurerm_nat_gateway_public_ip_association" "avd" {
  nat_gateway_id       = azurerm_nat_gateway.avd.id
  public_ip_address_id = azurerm_public_ip.nat.id
}

resource "azurerm_subnet_nat_gateway_association" "avd" {
  subnet_id      = azurerm_subnet.avd.id
  nat_gateway_id = azurerm_nat_gateway.avd.id
}