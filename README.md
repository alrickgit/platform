# platform

A self-serve internal developer platform on Azure. A team onboards with one YAML pull request,
Terraform builds their space, and they deploy with Helm and Argo CD from a template repo.

> Personal learning project on a personal Azure subscription. It is not production and uses nothing from any employer.

Status: Day 0 to Day 3 scaffolding. `validate` and `tflint` pass on all three stacks (Terraform 1.17.3, tflint 0.66.0). The Day 2 add-on charts and the Day 3 team chart render cleanly with `helm template` (Helm 4.3.3), and the team-file logic, JSON Schema and cross-stack wiring were tested with sample data. The bootstrap stack has been applied. Nothing else has been planned against Azure or applied yet.

Known formatting issue: `terraform fmt -check` fails on `bootstrap/versions.tf` (whitespace only, from an earlier edit). The bootstrap stack has no CI workflow, but run `terraform fmt` there before committing.

## How the stacks fit together
```
bootstrap (local state)  ->  creates the state storage and the CI identity. You paste its outputs into platform.tfvars and backend.hcl, once.
infra                    ->  VNet, AKS, ACR, Key Vault, Log Analytics, plus Argo CD and the root Application. Publishes its outputs.
tenancy                  ->  reads infra's outputs from remote state (resource group, cluster name, OIDC issuer) and builds each team's space.
```
Two shared files at the repo root hold every setting, so nothing is typed twice:
- `platform.tfvars` holds all variable values. Every stack reads it with `-var-file=../platform.tfvars`.
- `backend.hcl` says where the state lives. Every stack uses it, and only the state file name differs.

Terraform prints an "undeclared variable" warning for each value a stack does not use. That is expected with one shared file.

## Layout

| Path | Purpose | Day |
|---|---|---|
| `platform.tfvars.example` | The one variables file for every stack. Copy to `platform.tfvars` (git-ignored) | 0 |
| `backend.hcl.example` | The one backend file for every stack. Copy to `backend.hcl` (git-ignored) | 0 |
| `bootstrap/` | Remote state storage and the GitHub OIDC identity (local state, run once) | 0 |
| `infra/` | VNet, AKS (Azure CNI Overlay), ACR, Key Vault, Log Analytics, and the Argo CD install with its root Application | 1 and 2 |
| `.github/workflows/infra.yml` | fmt, validate, tflint, tfsec, plan on PR, apply on merge | 1 |
| `gitops/addons/` | One Argo CD Application per add-on (Kyverno, Traefik, kube-prometheus-stack), installed by Argo CD from Git | 2 |
| `tenancy/` | Per-team resources built from `teams/*.yaml`: namespaces, quota, network rules, identity, Key Vault, alerts, dashboard, Argo CD projects | 3 |
| `tenancy/charts/team-baseline/` | The Helm chart that puts the baseline objects in every team namespace | 3 |
| `teams/` | One YAML per team, plus `schema.json` and `_template.yaml` (the onboarding front door) | 3 |
| `.github/workflows/tenancy.yml` | Schema check, fmt, validate, tflint, tfsec, plan on PR, apply on merge | 3 |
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
cp platform.tfvars.example platform.tfvars     # fill in subscription_id, github_owner, location, prefix
cd bootstrap
terraform init
terraform plan -var-file=../platform.tfvars
terraform apply -var-file=../platform.tfvars
terraform output
```
Then put the three `tfstate_*` outputs into **both** `platform.tfvars` (the `tfstate_*` lines) and `backend.hcl`
(copy `backend.hcl.example`). They appear in both files because Terraform does not allow variables inside a backend block.

In the GitHub repo settings, add these **repository variables** (not secrets) from the outputs:
`AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `TFSTATE_RESOURCE_GROUP`,
`TFSTATE_STORAGE_ACCOUNT`, `TFSTATE_CONTAINER`. Also create an environment named `production`
(add yourself as a required reviewer for a manual apply gate).

Optional: to make CI use the same non-default values as your machine, paste the whole contents of
`platform.tfvars` into one more repository variable named `PLATFORM_TFVARS`. The workflows write it to a file before planning.

## Run the infra stack locally (first time)
Builds the cluster **and** installs Argo CD in one apply. This repo must be pushed to GitHub as a **public** repo first
(or add repository credentials to Argo CD), because Argo CD reads `gitops/addons/` from it.
```bash
cd infra
terraform init -backend-config=../backend.hcl -backend-config="key=infra.tfstate"
terraform plan -var-file=../platform.tfvars
terraform apply -var-file=../platform.tfvars
```
After that, changes go through pull requests and CI.

## What Argo CD does next (Day 2)
Terraform installs Argo CD and one root Application as the last step of the `infra` apply. Argo CD then reads `gitops/addons/` and installs
Kyverno, Traefik and kube-prometheus-stack by itself. Watch it happen:
```bash
az aks get-credentials --resource-group <rg> --name <aks>
kubectl -n argocd get applications
kubectl -n argocd port-forward svc/argocd-server 8080:443
```
To add or upgrade an add-on, change a manifest under `gitops/addons/` in a pull request. No Terraform run is needed.

**Capacity warning:** Argo CD, Kyverno, Traefik and kube-prometheus-stack together may not fit on two `Standard_B2s` nodes (4 GB RAM each). If pods stay `Pending` or get OOM-killed, use nodes with 8 GB RAM (for example `Standard_B2ms`, check availability and price) or add a third node, then re-apply `infra`.

## Onboard a team (Day 3)
Needs the `infra` stack applied and Argo CD to have synced the add-ons (the team chart creates `PrometheusRule` objects).
1. Copy `teams/_template.yaml` to `teams/<your-team>.yaml` and fill it in.
2. Open a pull request. CI checks the file against `teams/schema.json` and shows the Terraform plan.
3. Merge. The `tenancy` workflow applies it. For a manual first run, use the commands in `tenancy/README.md`.

The tenancy stack reads the resource group, cluster name and OIDC issuer from the `infra` stack's outputs, so there is nothing extra to configure.

What the team gets is listed in `teams/README.md`. The team's own repo (`<team>-app` by default) must exist for Argo CD to read it. Day 4 builds the template repo and automates creating it.

## Costs and cleanup
- Check current Azure prices before applying. AKS nodes and Log Analytics ingestion are the main costs.
- Stop the cluster when idle: `az aks stop --resource-group <rg> --name <aks>` (start with `az aks start`).
- Tear down in reverse order: `terraform destroy -var-file=../platform.tfvars` in `tenancy/` (if you applied it), then `infra/` (this also removes Argo CD), then `bootstrap/` when you are completely finished.

## Before you trust any of this
- Static checks pass, but a clean `validate` does not prove the plan will work. The first `terraform plan` against Azure can still fail on things validation cannot see: VM size or quota in your region, name availability, and the AKS Cilium settings.
- `tfsec` has not been run locally (it runs in CI). Expect it to flag lab shortcuts such as Key Vault purge protection being off.
- Commit the generated `.terraform.lock.hcl` files in `bootstrap/`, `infra/` and `tenancy/` so everyone uses the same provider versions.
- The `infra` stack configures its Helm provider from the AKS cluster it creates. That works for a first apply, but never replace the cluster without removing the Argo CD releases from state first (see `docs/decisions.md`, entry 2).
- GitHub Action versions in the workflow are placeholders. Check the latest releases and pin each to a commit SHA.
