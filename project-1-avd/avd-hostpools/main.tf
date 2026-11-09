# Existing resources (read, not created)
data "azurerm_resource_group" "avd" {
  name = "rg-avdlab"
}

data "azurerm_virtual_desktop_workspace" "ws" {
  name                = "vdws-avd-lab-eus-001"
  resource_group_name = data.azurerm_resource_group.avd.name
}

# 5 host pools from one block
resource "azurerm_virtual_desktop_host_pool" "pool" {
  for_each = var.host_pools

  name                     = "vdpool-${each.key}-lab-eus-001"
  friendly_name            = each.value.friendly_name
  location                 = data.azurerm_resource_group.avd.location
  resource_group_name      = data.azurerm_resource_group.avd.name
  type                     = each.value.type
  load_balancer_type       = each.value.type == "Personal" ? "Persistent" : "BreadthFirst"
  maximum_sessions_allowed = each.value.type == "Personal" ? null : each.value.max_sessions
  preferred_app_group_type = "Desktop"
  custom_rdp_properties    = "targetisaadjoined:i:1;enablerdsaadauth:i:1;"

  personal_desktop_assignment_type = each.value.type == "Personal" ? "Automatic" : null

  tags = {
    environment = "lab"
    owner       = "muhammed"
    department  = each.key
    managed_by  = "terraform"
  }

  lifecycle {
    ignore_changes = [vm_template]
  }
}

# One desktop app group per pool
resource "azurerm_virtual_desktop_application_group" "desktop" {
  for_each = var.host_pools

  name                = "vdag-${each.key}-lab-eus-001"
  location            = data.azurerm_resource_group.avd.location
  resource_group_name = data.azurerm_resource_group.avd.name
  type                = "Desktop"
  host_pool_id        = azurerm_virtual_desktop_host_pool.pool[each.key].id
  friendly_name       = each.value.friendly_name
}

# Publish each app group to the existing workspace
resource "azurerm_virtual_desktop_workspace_application_group_association" "ws" {
  for_each = var.host_pools

  workspace_id         = data.azurerm_virtual_desktop_workspace.ws.id
  application_group_id = azurerm_virtual_desktop_application_group.desktop[each.key].id
}
