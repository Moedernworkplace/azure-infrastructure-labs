terraform {
  required_version = ">= 1.6"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
  backend "azurerm" {
    resource_group_name  = "rg-tfstate-lab-eus-001"
    storage_account_name = "sttfstatelabeus001mi"
    container_name       = "tfstate"
    key                  = "avd-hostpools.tfstate"
    subscription_id      = "248cf55c-6a7d-4c02-8091-c825054f4e81"
    use_azuread_auth     = true
  }
}

provider "azurerm" {
  features {}
  subscription_id                 = "248cf55c-6a7d-4c02-8091-c825054f4e81"
  resource_provider_registrations = "none"
}
