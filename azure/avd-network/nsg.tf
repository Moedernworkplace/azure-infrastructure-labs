locals {
  avd_outbound = {
    wvd-https  = { priority = 100, protocol = "Tcp", port = "443", dest = "WindowsVirtualDesktop" }
    wvd-relay  = { priority = 110, protocol = "Udp", port = "3478", dest = "WindowsVirtualDesktop" }
    entra      = { priority = 120, protocol = "Tcp", port = "443", dest = "AzureActiveDirectory" }
    monitor    = { priority = 130, protocol = "Tcp", port = "443", dest = "AzureMonitor" }
    storage    = { priority = 140, protocol = "Tcp", port = "443", dest = "Storage" }
    azurecloud = { priority = 150, protocol = "Tcp", port = "443", dest = "AzureCloud" }
    certs      = { priority = 160, protocol = "Tcp", port = "80", dest = "AzureFrontDoor.FirstParty" }
    activation = { priority = 170, protocol = "Tcp", port = "1688", dest = "Internet" }
    platform   = { priority = 180, protocol = "Tcp", port = "80", dest = "168.63.129.16/32" }
    imds       = { priority = 190, protocol = "Tcp", port = "80", dest = "169.254.169.254/32" }
  }
}

resource "azurerm_network_security_group" "avd" {
  name                = "nsg-avd-lab-eus-001"
  location            = azurerm_resource_group.net.location
  resource_group_name = azurerm_resource_group.net.name
  tags                = local.tags

  dynamic "security_rule" {
    for_each = local.avd_outbound
    content {
      name                       = "allow-${security_rule.key}-out"
      priority                   = security_rule.value.priority
      direction                  = "Outbound"
      access                     = "Allow"
      protocol                   = security_rule.value.protocol
      source_port_range          = "*"
      destination_port_range     = security_rule.value.port
      source_address_prefix      = "*"
      destination_address_prefix = security_rule.value.dest
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "avd" {
  subnet_id                 = azurerm_subnet.avd.id
  network_security_group_id = azurerm_network_security_group.avd.id
}