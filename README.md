# platform

A self-serve internal developer platform on Azure. A team onboards with one YAML pull request,
Terraform builds their space, and they deploy with Helm and Argo CD from a template repo.

> Personal learning project on a personal Azure subscription. It is not production and uses nothing from any employer.

Status: Day 0, Day 1 and Day 2 scaffolding. `terraform fmt`, `validate` and `tflint` pass on the `bootstrap`, `infra` and `cluster` stacks (Terraform 1.17.3, tflint 0.66.0), and the add-on manifests parse. All five Helm charts (Argo CD, argocd-apps, Kyverno, Traefik, kube-prometheus-stack) render cleanly with `helm template` (Helm 4.3.3) using the exact values in this repo, and the settings show up in the rendered output. Nothing has been planned against Azure or applied to a cluster yet.

## Layout

| Path | Purpose | Day |
|---|---|---|
| `bootstrap/` | Remote state storage and the GitHub OIDC identity (local state, run once) | 0 |
| `infra/` | VNet, AKS (Azure CNI Overlay), ACR, Key Vault, Log Analytics | 1 |
| `.github/workflows/infra.yml` | fmt, validate, tflint, tfsec, plan on PR, apply on merge (infra stack only for now) | 1 |
| `cluster/` | Installs Argo CD and the root Application with Terraform | 2 |
| `gitops/addons/` | One Argo CD Application per add-on (Kyverno, Traefik, kube-prometheus-stack), installed by Argo CD from Git | 2 |
| `tenancy/` | Per-team resources built from `teams/*.yaml` | 3 |
| `teams/` | One YAML per team (the onboarding front door) | 3 |
| `docs/decisions.md` | Why each choice was made, and the trade-offs | ongoing |

The sibling folder `../template-app` will hold the app template repo (Day 4).

## Day 0 checklist (you do these, nothing here can do them for you)
1. Use a **personal** Azure subscription. Never an employer one.
2. Set a **budget alert** (for example 10 dollars) before creating anything.
3. Install the tools: Azure CLI, Terraform (1.6 or newer), tflint, and Git. Or use Azure Cloud Shell, which has most of them.
4. `az login`, then `az account set --subscription <your-subscription-id>`.
5. Check VM size availability and quota in your region (default is `Standard_B2s`, `centralindia`).
6. Create the GitHub repo `platform` under your own account (public or private), and push this folder.

## Run the bootstrap (once)
```bash
cd bootstrap
cp terraform.tfvars.example terraform.tfvars   # fill in your subscription id and GitHub username
terraform init
terraform plan
terraform apply
terraform output
```
Then, in the GitHub repo settings, add these **repository variables** (not secrets) from the outputs:
`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `TFSTATE_RESOURCE_GROUP`,
`TFSTATE_STORAGE_ACCOUNT`, `TFSTATE_CONTAINER`. Also create an environment named `production`
(add yourself as a required reviewer for a manual apply gate).

## Run the infra stack locally (first time)
```bash
cd infra
cp terraform.tfvars.example terraform.tfvars
cp backend.hcl.example backend.hcl             # fill in from bootstrap outputs
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```
After that, changes go through pull requests and CI.

## Install Argo CD and the add-ons (Day 2)
Needs the `infra` stack applied and this repo pushed to GitHub as a **public** repo (or add repository credentials to Argo CD).
```bash
cd cluster
cp terraform.tfvars.example terraform.tfvars   # use the infra outputs for resource group and cluster name
cp backend.hcl.example backend.hcl
terraform init -backend-config=backend.hcl
terraform plan
terraform apply
```
Terraform installs Argo CD and one root Application. Argo CD then reads `gitops/addons/` and installs
Kyverno, Traefik and kube-prometheus-stack by itself. Watch it happen:
```bash
az aks get-credentials --resource-group <rg> --name <aks>
kubectl -n argocd get applications
kubectl -n argocd port-forward svc/argocd-server 8080:443
```
To add or upgrade an add-on, change a manifest under `gitops/addons/` in a pull request. No Terraform run is needed.

**Capacity warning:** Argo CD, Kyverno, Traefik and kube-prometheus-stack together may not fit on two `Standard_B2s` nodes (4 GB RAM each). If pods stay `Pending` or get OOM-killed, use nodes with 8 GB RAM (for example `Standard_B2ms`, check availability and price) or add a third node, then re-apply `infra`.

## Costs and cleanup
- Check current Azure prices before applying. AKS nodes and Log Analytics ingestion are the main costs.
- Stop the cluster when idle: `az aks stop --resource-group <rg> --name <aks>` (start with `az aks start`).
- Tear down: `terraform destroy` in `infra/`, then in `bootstrap/` when you are completely finished.

## Before you trust any of this
- Static checks pass, but a clean `validate` does not prove the plan will work. The first `terraform plan` against Azure can still fail on things validation cannot see: VM size or quota in your region, name availability, and the AKS Cilium settings.
- `tfsec` has not been run locally (it runs in CI). Expect it to flag lab shortcuts such as Key Vault purge protection being off.
- Commit the generated `.terraform.lock.hcl` files in `bootstrap/` and `infra/` so everyone uses the same provider versions.
- GitHub Action versions in the workflow are placeholders. Check the latest releases and pin each to a commit SHA.
