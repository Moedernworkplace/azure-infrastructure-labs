variable "host_pools" {
  description = "Host pools to create, keyed by short name"
  type = map(object({
    type          = string
    max_sessions  = number
    friendly_name = string
  }))

  default = {
    finance     = { type = "Pooled", max_sessions = 4, friendly_name = "Finance Desktop" }
    hr          = { type = "Pooled", max_sessions = 4, friendly_name = "HR Desktop" }
    it          = { type = "Pooled", max_sessions = 2, friendly_name = "IT Admin Desktop" }
    dev         = { type = "Personal", max_sessions = 1, friendly_name = "Developer Desktop" }
    contractors = { type = "Pooled", max_sessions = 4, friendly_name = "Contractor Desktop" }
  }
}
variable "session_host_count" {
  description = "Number of session hosts in the dev pool"
  type        = number
  default     = 1
}

variable "session_host_size" {
  type    = string
  default = "Standard_D2als_v7"
}

variable "admin_username" {
  type    = string
  default = "labadmin"
}

variable "admin_password" {
  type      = string
  sensitive = true
}

variable "avd_agent_package_url" {
  description = "DSC package that installs the AVD agent, read from a working host on Oct 28"
  type        = string
  default     = "https://wvdportalstorageblob.blob.core.windows.net/galleryartifacts/Configuration_1.0.03575.1577.zip"
}

variable "avd_user_object_id" {
  description = "Entra object ID of AVD User 1"
  type        = string
}