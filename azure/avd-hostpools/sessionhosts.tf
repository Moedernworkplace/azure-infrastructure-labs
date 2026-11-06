data "azurerm_subnet" "avd" {
  name                 = "snet-avd-lab-eus-001"
  virtual_network_name = "vnet-avd-lab-eus-001"
  resource_group_name  = "rg-avd-net-lab-eus-001"
}

resource "azurerm_virtual_desktop_host_pool_registration_info" "dev" {
  hostpool_id     = azurerm_virtual_desktop_host_pool.pool["dev"].id
  expiration_date = timeadd(timestamp(), "24h")

  lifecycle {
    ignore_changes = [expiration_date]
  }
}

resource "azurerm_network_interface" "sh" {
  count               = var.session_host_count
  name                = "nic-avdsh-lab-eus-${format("%03d", count.index + 1)}"
  location            = data.azurerm_resource_group.avd.location
  resource_group_name = data.azurerm_resource_group.avd.name

  ip_configuration {
    name                          = "internal"
    subnet_id                     = data.azurerm_subnet.avd.id
    private_ip_address_allocation = "Dynamic"
  }

  tags = { env = "lab", workload = "avd" }
}

resource "azurerm_windows_virtual_machine" "sh" {
  count                 = var.session_host_count
  name                  = "vm-avdsh-lab-eus-${format("%03d", count.index + 1)}"
  computer_name         = "avddev${count.index}"
  location              = data.azurerm_resource_group.avd.location
  resource_group_name   = data.azurerm_resource_group.avd.name
  size                  = var.session_host_size
  admin_username        = var.admin_username
  admin_password        = var.admin_password
  network_interface_ids = [azurerm_network_interface.sh[count.index].id]
  secure_boot_enabled   = true
  vtpm_enabled          = true

  identity {
    type = "SystemAssigned"
  }

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "StandardSSD_LRS"
  }

  source_image_reference {
    publisher = "microsoftwindowsdesktop"
    offer     = "windows-11"
    sku       = "win11-26h2-ent"
    version   = "latest"
  }

  tags = { env = "lab", workload = "avd" }
}
resource "azurerm_virtual_machine_extension" "aad_login" {
  count                      = var.session_host_count
  name                       = "AADLoginForWindows"
  virtual_machine_id         = azurerm_windows_virtual_machine.sh[count.index].id
  publisher                  = "Microsoft.Azure.ActiveDirectory"
  type                       = "AADLoginForWindows"
  type_handler_version       = "1.0"
  auto_upgrade_minor_version = true
}

resource "azurerm_virtual_machine_extension" "avd_agent" {
  count                      = var.session_host_count
  name                       = "Microsoft.PowerShell.DSC"
  virtual_machine_id         = azurerm_windows_virtual_machine.sh[count.index].id
  publisher                  = "Microsoft.Powershell"
  type                       = "DSC"
  type_handler_version       = "2.73"
  auto_upgrade_minor_version = true

  settings = jsonencode({
    modulesUrl            = var.avd_agent_package_url
    configurationFunction = "Configuration.ps1\\AddSessionHost"
    properties = {
      hostPoolName             = azurerm_virtual_desktop_host_pool.pool["dev"].name
      aadJoin                  = true
      UseAgentDownloadEndpoint = true
      aadJoinPreview           = false
      mdmId                    = ""
      registrationInfoTokenCredential = {
        UserName = "PLACEHOLDER_DO_NOT_USE"
        Password = "PrivateSettingsRef:RegistrationInfoToken"
      }
      sessionHostConfigurationLastUpdateTime = ""
    }
  })

  protected_settings = jsonencode({
    Items = {
      RegistrationInfoToken = azurerm_virtual_desktop_host_pool_registration_info.dev.token
    }
  })

  depends_on = [azurerm_virtual_machine_extension.aad_login]

  lifecycle {
    ignore_changes = [protected_settings]
  }
}