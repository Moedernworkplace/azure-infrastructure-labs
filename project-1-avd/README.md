# Azure Virtual Desktop Lab (Terraform)

> **This is a lab, not production.** It models a real AVD deployment pattern so I can practice and demonstrate Azure infrastructure skills. Where something would be different in production, it is called out in [Production considerations](#production-considerations).

## What I'm building

An Azure Virtual Desktop (AVD) environment where:

- session hosts have **no public IP** and reach the AVD service through an **explicit egress path** (NAT Gateway),
- the AVD network is **peered to a hub VNet**,
- user profiles (FSLogix) are meant to live on **Azure Files behind a private endpoint**,
- everything is **Terraform**, with state in **Azure Storage using Entra ID authentication** (no keys).

**Why this project exists:** my first session host, built in the portal on Oct 12, failed with `VMExtensionProvisioningError`. The DSC extension could not download the AVD agent because the subnet was private and had no outbound path. This repo is the rebuild: fix the root cause with an explicit egress design, then make every step repeatable as code.

## Architecture

```mermaid
flowchart LR
  user(["User signs in with Entra ID"])

  subgraph cp["rg-avdlab : control plane + profile storage (stack avd-hostpools)"]
    direction TB
    ws["Workspace<br/>vdws-avd-lab-eus-001"]
    pools["5 host pools + 5 app groups<br/>finance, hr, it, contractors = Pooled<br/>dev = Personal"]
    pe["Private endpoint (file)"]
    stor["Storage account<br/>Azure Files share fslogix-profiles"]
    dns["Private DNS zone<br/>privatelink.file.core.windows.net"]
    ws --> pools
    pe --> stor
    dns -. "resolves to private IP" .-> pe
  end

  subgraph netrg["rg-avd-net-lab-eus-001 : network (stack avd-network)"]
    direction TB
    nsg["NSG: outbound allow rules<br/>AVD, Entra, Monitor, Storage tags"]
    sh["Session host (dev pool)<br/>VNet 10.30.0.0/16, subnet 10.30.1.0/24<br/>Entra joined, no public IP, no default outbound"]
    nat["NAT Gateway + static public IP"]
    nsg -. "attached to subnet" .- sh
    sh -- "all outbound" --> nat
  end

  hub["Hub VNet 10.0.0.0/16<br/>built earlier"]
  net(["Internet / AVD service"])
  tf[("Terraform state in Azure Storage<br/>Entra auth, one key per stack")]

  user --> ws
  pools -. "host registers with token" .-> sh
  sh -- "SMB over private IP" --> pe
  sh <-- "peering, both directions" --> hub
  nat --> net
  tf -.- cp
  tf -.- netrg

  classDef ok fill:#d1fae5,stroke:#059669,color:#064e3b
  classDef confirm fill:#fef3c7,stroke:#d97706,color:#78350f
  classDef existing fill:#e5e7eb,stroke:#6b7280,color:#111827
  class pools,ws,nat,hub,tf ok
  class sh,nsg,stor,pe,dns confirm
  class net,user existing
```

**Colour key:** green = applied. Amber = written in code, confirm it is applied (see [Status](#status)). Grey = outside this code.

## How to read this repo

Two Terraform stacks, each with its own state file. Apply them in this order:

```
.
├── avd-network/            STACK 1: network and egress (apply first)
│   ├── main.tf             resource group, VNet 10.30.0.0/16, subnet, NAT Gateway + public IP
│   ├── nsg.tf              NSG with outbound rules for AVD, Entra, Monitor, Storage
│   ├── peering.tf          peering AVD VNet <-> hub, both directions
│   └── providers.tf        provider + remote state backend (key avd-network.tfstate)
└── avd-hostpools/          STACK 2: AVD control plane, session host, profiles (apply second)
    ├── main.tf             5 host pools, 5 desktop app groups, workspace associations (for_each)
    ├── imports.tf          import blocks that re-adopted resources after state was lost
    ├── sessionhosts.tf     registration token, NIC, VM, Entra join + AVD agent extensions
    ├── access.tf           role assignments so a user can see the desktop and sign in
    ├── storage.tf          storage account, Azure Files share, share permission
    ├── privateendpoint.tf  private DNS zone, VNet link, private endpoint for Azure Files
    ├── variables.tf        inputs (host pool map, VM size, secrets without defaults)
    └── providers.tf        provider + remote state backend (key avd-hostpools.tfstate)
```

**Why two stacks:** the network changes rarely and everything depends on it. Splitting it keeps a host pool mistake from touching the NAT Gateway or peering. Stack 2 finds the subnet with a `data` source, so stack 1 must exist first.

## Design choices and why

| Choice | Why |
|---|---|
| NAT Gateway for egress | Fixes the Oct 12 failure without public IPs on VMs. Outbound-only, one predictable public IP. Cheaper and simpler than Azure Firewall for a lab. |
| `default_outbound_access_enabled = false` on the subnet | Makes egress explicit. Nothing leaves the subnet except through the NAT Gateway, so a missing path fails loudly instead of depending on an implicit default. |
| No public IP and no inbound RDP | AVD uses reverse connect: the session host dials out to the service. |
| `for_each` over a `host_pools` map | One block builds all 5 pools and app groups. Adding a pool is one line in a variable. |
| Entra join, not AD DS | Cloud-only identities. Needs the `Virtual Machine User Login` and `Desktop Virtualization User` roles. |
| Remote state, Entra auth, no keys | Cloud Shell state was lost once (see troubleshooting). State in a storage account survives that. |
| CAF naming and tags (`env=lab`, `workload=avd`) | Resources are identifiable and filterable. |
| Secrets as `sensitive` variables with no default | `admin_password` is never in code. It is supplied at run time and `*.tfvars` is gitignored. |

## Security baseline

- No public IPs on VMs. No inbound rules; outbound rules use service tags.
- Admin password is a sensitive variable with no default. State and `*.tfvars` are gitignored.
- State backend uses `use_azuread_auth`, not an access key.
- Azure Files is reached through a private endpoint, with a private DNS zone linked to the AVD VNet.
- Trusted launch (secure boot and vTPM) on the session host.

## Run it

Prerequisites: `az login`, Terraform 1.6+, and the state storage account (created once, outside this code).

```powershell
# Stack 1
cd avd-network
terraform init
terraform plan -out tfplan
terraform apply tfplan

# Stack 2
cd ../avd-hostpools
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

Required inputs with no default (put them in a gitignored `terraform.tfvars`, never in code):

| Variable | What it is |
|---|---|
| `admin_password` | Local admin password for the session host (sensitive) |
| `avd_user_object_id` | Entra object ID of the test user who gets access |

Useful variables with defaults: `session_host_count` (1), `session_host_size`, `admin_username`, `avd_agent_package_url`, `host_pools`.

Tear down in reverse order (stack 2, then stack 1) with `terraform destroy`. The NAT Gateway and VM bill while they exist.

## Status

| Piece | State | Confirm with |
|---|---|---|
| NAT Gateway, public IP, subnet association | Applied | `terraform state list` in `avd-network` |
| Peering AVD <-> hub | Applied | both links show Connected |
| AVD VNet, subnet | Applied | `terraform state list` in `avd-network` |
| NSG with outbound rules | **Confirm applied** | `terraform state list` in `avd-network` |
| 5 host pools, 5 app groups, workspace associations | Applied (adopted by import) | `terraform state list` in `avd-hostpools` |
| Session host built in the portal on the fixed network | Registered and Available (proved the network and agent path) | portal, host pool > Session hosts |
| Session host built by Terraform (`sessionhosts.tf`) | **Confirm applied** | `terraform state list`, portal host status |
| Storage account, file share, private endpoint, private DNS | **Confirm applied** | `terraform state list` in `avd-hostpools` |
| FSLogix agent installed and configured on the host | **Not done** | profile container appears on the share |
| Scaling plan, monitoring, CI/CD pipeline | Not started | |

## Troubleshooting: what broke and how I fixed it

| # | Symptom | Root cause | Fix |
|---|---|---|---|
| 1 | Session host deployment failed with `VMExtensionProvisioningError`. DSC extension retried and gave up. | Subnet was private with no outbound path, so the AVD agent package could not be downloaded. | Explicit egress: NAT Gateway on the subnet, no public IPs. `default_outbound_access_enabled = false` keeps it explicit. |
| 2 | Terraform state was gone after a Cloud Shell session ended. | Cloud Shell is ephemeral and the state was local. | Rebuilt state with `import` blocks (`imports.tf`), then moved state to Azure Storage with Entra auth, versioning and locking. |
| 3 | `plan` kept showing a change on the personal host pool. | The API normalizes `maximum_sessions_allowed` for personal pools, so a value in code never matched. | Set it to `null` for Personal pools with a conditional in `main.tf`. |
| 4 | New AVD VNet could not be peered cleanly. | Its address space overlapped an existing spoke. "Validation passed" does not check overlap. | Moved the AVD VNet to `10.30.0.0/16`. Plan address space before building. |
| 5 | Design note: the registration token and extension settings would show a diff on every plan. | `timestamp()` changes each run, and Azure never returns protected extension settings. | `ignore_changes` on `expiration_date` and `protected_settings`. Side effect: the token lasts 24 hours, so adding a host later needs a fresh token. |
| 6 | The agent package URL needed to match a known-good one. | The AVD DSC package version changes over time, and an old URL can fail. | Read the package URL from a working portal-built host (Oct 28) and kept it in a variable (`avd_agent_package_url`), so updating it is a one-line change. |
| 7 | VM create failed with `QuotaExceeded`. | Two limits apply: the regional vCPU total and the VM family. The trial subscription capped both at 4 cores, and some sizes were blocked for the subscription. | Confirmed with `az vm list-usage`. VM size is a variable so it can be changed without editing code. |

## Production considerations

What I would change before running this for a real company:

- **Egress:** Azure Firewall with forced tunneling and the AVD FQDN tag, instead of a plain NAT Gateway. The NSG rules here are explicit allows, but the platform default outbound rule still allows internet, so they document required endpoints rather than enforce them. A real allowlist needs a deny-all outbound rule at the end.
- **Storage:** disable public network access, use a dedicated private endpoint subnet, link the private DNS zone to the hub and add conditional forwarding for on-prem. Use ZRS and a Premium share for profile performance.
- **Identity:** confirm Entra Kerberos works for the user type in use, and add Conditional Access and Intune compliance for session hosts.
- **Secrets:** admin password from Key Vault, not a variable. No hardcoded subscription ID in `providers.tf`; use an environment variable and partial backend config.
- **Delivery:** GitHub Actions with OIDC, plan on pull request, reviewed apply, drift detection. No applies from a laptop.
- **Operations:** scaling plan, AVD Insights with Log Analytics, image built in Compute Gallery, host replacement instead of in-place changes.

## References

I compared my design against public AVD Terraform examples (the Claranet AVD module, a community AVD repo, and Microsoft Learn). I rebuilt what I used myself and credit those sources for patterns only.
