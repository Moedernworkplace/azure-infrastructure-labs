locals {
  avd = "/subscriptions/248cf55c-6a7d-4c02-8091-c825054f4e81/resourceGroups/rg-avdlab/providers/Microsoft.DesktopVirtualization"
}

import {
  for_each = var.host_pools
  to       = azurerm_virtual_desktop_host_pool.pool[each.key]
  id       = "${local.avd}/hostPools/vdpool-${each.key}-lab-eus-001"
}

import {
  for_each = var.host_pools
  to       = azurerm_virtual_desktop_application_group.desktop[each.key]
  id       = "${local.avd}/applicationGroups/vdag-${each.key}-lab-eus-001"
}

import {
  for_each = var.host_pools
  to       = azurerm_virtual_desktop_workspace_application_group_association.ws[each.key]
  id       = "${local.avd}/workspaces/vdws-avd-lab-eus-001|${local.avd}/applicationGroups/vdag-${each.key}-lab-eus-001"
}

import {
  to = azurerm_role_assignment.desktop_user
  id = "${local.avd}/applicationGroups/vdag-dev-lab-eus-001/providers/Microsoft.Authorization/roleAssignments/6acb8d66-6205-4a60-b040-9086ab424093"
}

