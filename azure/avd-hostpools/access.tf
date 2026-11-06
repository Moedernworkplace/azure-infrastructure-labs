resource "azurerm_role_assignment" "vm_login" {
  count                = var.session_host_count
  scope                = azurerm_windows_virtual_machine.sh[count.index].id
  role_definition_name = "Virtual Machine User Login"
  principal_id         = var.avd_user_object_id
}
resource "azurerm_role_assignment" "desktop_user" {
  scope                = azurerm_virtual_desktop_application_group.desktop["dev"].id
  role_definition_name = "Desktop Virtualization User"
  principal_id         = var.avd_user_object_id
}
