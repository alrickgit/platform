# Decisions

A running log of why things are built this way. Interviewers ask "why", so keep this honest and
update it as you learn. Each entry: the choice, the reason, the trade-off, what you would change at scale.

## 1. Three Terraform stacks, each with its own state (changed 2026-12-29)
- **Choice:** `bootstrap` (state storage and CI identity), `infra` (Azure resources plus the Argo CD install), `tenancy` (per-team resources from `teams/*.yaml`).
- **Why:** each stack depends on the one before it, and team changes should never be able to touch the cluster or Argo CD itself. Onboarding a team runs often and must stay small and safe. Building a cluster runs rarely.
- **Changed:** there used to be a fourth `cluster` stack that only installed Argo CD. It was merged into `infra` so one apply builds the cluster and hands it to Argo CD. See entry 2 for the cost of that.
- **Trade-off:** three states and more pipelines to run. A single stack would be simpler, but a routine team onboarding would then plan against the whole platform.

## 2. Terraform installs Argo CD, Argo CD installs the rest (changed 2026-12-28, merged into infra 2026-12-29)
- **Choice:** Terraform installs Argo CD and one root Application. Everything else that runs in the cluster (Kyverno, Traefik, kube-prometheus-stack) is an Application manifest in `gitops/addons/`, reconciled by Argo CD. Terraform still builds all Azure infrastructure.
- **Why:** it is the standard bootstrap pattern. Add-on versions and values live in Git, so an upgrade is a pull request with a diff, drift is corrected automatically, and adding an add-on needs no Terraform run.
- **Replaces:** the earlier decision to install every add-on with `helm_release`. That kept one tool in charge but made add-on changes a Terraform apply and hid drift.
- **Trade-off:** two tools now own cluster state, so the boundary has to be clear: Terraform owns Azure resources and the Argo CD install, Argo CD owns everything in `gitops/`. Argo CD is not managing itself yet (a later improvement is to adopt its own release into GitOps).
- **Root Application is created with the argocd-apps chart**, not `kubernetes_manifest`, because that resource needs the Application CRD at plan time and the CRD is installed in the same apply.
- **Argo CD lives in the `infra` stack. The cost:** the helm provider is configured from `azurerm_kubernetes_cluster.main`, a resource created by the same stack, so its connection details are unknown until the cluster exists. The first apply works because Terraform builds the cluster first. The usual advice is to keep cluster creation and in-cluster resources in separate configurations, for these reasons:
  - If the cluster is ever replaced, the provider can still point at the old API server while the helm releases sit in state. Remove them from state first (`terraform state rm helm_release.root_app helm_release.argocd`), replace the cluster, then apply.
  - On destroy, the helm releases must go before the cluster. Terraform orders this correctly because of the provider dependency, but a half-failed destroy can leave the provider unable to connect.
  - A broken cluster blocks every other infra change, because the provider cannot be configured.
- **Why it was still chosen:** one apply from nothing to a working GitOps cluster, and one fewer state and pipeline for a lab. At scale, split it back out.

## 3. Bootstrap stack with local state
- **Choice:** `bootstrap/` creates the state storage and the CI identity, using local state.
- **Why:** the remote backend cannot store the state of the thing that creates it.
- **Trade-off:** one state file to keep safe, kept out of git.

## 4. GitHub Actions authenticates with OIDC federation
- **Choice:** federated credentials for the main branch and pull requests. No client secret is stored.
- **Why:** nothing to leak or rotate.
- **Trade-off (lab simplification):** the CI identity has Contributor and User Access Administrator on the whole subscription. In a real organisation: scope to resource groups, use a custom role, and require reviewer approval for apply.

## 5. Azure CNI Overlay (with Cilium by default)
- **Choice:** pods get overlay addresses, not VNet addresses.
- **Why:** avoids exhausting VNet IPs and gives you a real network plugin to explain (a gap in your work history).
- **Trade-off:** pods are not directly routable from the VNet. Set `use_cilium = false` for the Azure policy engine instead.

## 6. Lab-only shortcuts (change before anything real)
- Key Vault purge protection is off and soft-delete is 7 days, so you can destroy and rebuild.
- AKS uses the Free tier and local accounts are enabled. The helm provider in `infra` and the kubernetes and helm providers in `tenancy` authenticate with the cluster's local admin certificate. Move to Entra ID login (kubelogin) and disable local accounts.
- Registry is Basic with the admin account off.
- Grafana keeps the chart's default admin credentials and is reachable only through `kubectl port-forward`. Replace with a Key Vault secret before exposing it.
- Alertmanager is off, Kyverno runs one admission replica, and Argo CD has Dex and notifications disabled, all to fit small nodes. Turn them on as needed.
- The Traefik Service is a `LoadBalancer`, which creates an Azure load balancer and public IP (small hourly cost).
- Argo CD tracks the `main` branch of a public repo with automated sync, prune and self-heal. A private repo needs repository credentials added to Argo CD first.

## 7. Everything is pinned
- Terraform providers use `~>` ranges with committed lock files. Helm charts are pinned to exact versions (Argo CD chart 10.20.14, argocd-apps 2.0.10, Kyverno 3.10.0, Traefik 43.4.0, kube-prometheus-stack 96.11.1 at the time of writing).
- **Why:** upgrades should be deliberate and reviewable. Check release notes before changing a pin.

## 8. Team onboarding: one YAML file per team (Day 3)
- **Choice:** `teams/<team>.yaml` is the only thing a team writes for the platform. The `tenancy` stack reads every file with `fileset` and `yamldecode`, then uses `for_each`, so adding or removing a file adds or removes the team's resources.
- **Checked twice:** `teams/schema.json` runs in CI first and gives readable errors. Terraform `precondition` checks are the backstop if someone runs Terraform by hand.
- **Gotcha worth remembering:** to skip files starting with `_`, the glob must be `[^_]*.yaml`. Terraform reads `[!_]` as "`!` or `_`", which matched only the template and silently skipped every real team. Found by testing with sample files.

## 9. What each team environment gets
- A namespace per team and environment (`<team>-dev`, `<team>-prod`), with the Pod Security `baseline` level enforced.
- Quota and default limits, ingress closed by default (open to the same namespace, the ingress controller and monitoring), a `workload` service account, baseline alerts and a dashboard.
- All of it comes from one local Helm chart (`tenancy/charts/team-baseline`) installed by Terraform. A checksum of the chart files is passed as a value, so editing the chart upgrades every team.
- **Egress is left open** in the lab, because most apps call out to something. Tightening it is a later step.

## 10. A Key Vault and a managed identity per team
- **Why a vault per team:** Key Vault RBAC cannot grant access to "secrets starting with payments-", so a shared vault would let every team read every secret. A vault per team gives real isolation, and a standard vault has no fixed monthly fee (check current pricing).
- **How pods use it:** one managed identity per team, one federated credential per team namespace bound to the `workload` service account, and the identity gets Key Vault Secrets User on its own vault only.

## 11. Dashboards and alerts are Kubernetes objects, not Grafana API calls
- **Choice:** the dashboard is a ConfigMap that Grafana's sidecar discovers (folder named after the team), and the alerts are a `PrometheusRule`.
- **Why:** Grafana is a ClusterIP service with default credentials, so Terraform running in CI cannot reach it. Kubernetes objects need nothing extra and fit GitOps.
- **Trade-off:** Alertmanager is off, so alerts are visible in Prometheus and Grafana but nothing notifies anyone yet. Turn Alertmanager on when you build the SLO alerts.
- **Dependency:** the tenancy stack needs the monitoring add-on synced first, because `PrometheusRule` is one of its CRDs.

## 12. Two Argo CD projects per team, and a known gap
- **Choice:** `<team>-bootstrap` may only create `Application` objects in the `argocd` namespace. `<team>` may deploy from the team's repo into the team's namespaces only, with no cluster-scoped resources, and cannot touch quotas, network policies or RBAC.
- **Why two:** if the team's own project could write into `argocd`, a team could edit Argo CD's own configuration. Whitelisting only `Application` there closes that.
- **KNOWN GAP (do not hide this):** a team's Application manifest sets its own `project:`. If it names `default`, which allows everything, it escapes the guardrails. Options to fix: lock down `default` (move the platform add-ons into their own project first), use Argo CD "Applications in any namespace" with `sourceNamespaces`, or have the platform generate the Applications with an ApplicationSet. Prove the gap and the fix with an isolation test on Day 5.
- **Unverified default:** the chart drops the empty `clusterResourceWhitelist`, so this relies on Argo CD denying cluster-scoped resources when none are whitelisted. Test it on the cluster by trying to deploy a ClusterRole from a team app.

## 13. RBAC is optional until the cluster has Entra integration
- **Choice:** `rbac.groupObjectId` in the team file creates a RoleBinding to the built-in `edit` ClusterRole.
- **Limit:** it only takes effect once AKS has Entra ID integration, which the infra stack does not enable yet. Until then, cluster access is through the lab's admin credentials.

## 14. One variables file, one backend file, and stack outputs passed through remote state (2026-12-29)
- **Choice:** `platform.tfvars` at the repo root holds every variable value, and every stack reads it with `-var-file=../platform.tfvars`. `backend.hcl` at the root says where state lives, and each stack adds only its own `key`. The tenancy stack reads the infra stack's outputs (resource group, cluster name, OIDC issuer) with `terraform_remote_state`.
- **Why:** each stack used to carry its own `terraform.tfvars` and `backend.hcl`, so the subscription id, prefix and storage account were typed three or four times, and the infra outputs were copied into the next stack by hand. Any typo or stale copy meant a stack quietly pointing at the wrong thing.
- **Trade-offs:**
  - Terraform prints an "undeclared variable" warning for each value a stack does not use. Harmless, and the cost of one shared file.
  - The three `tfstate_*` values appear in both `platform.tfvars` (so tenancy can read infra's state) and `backend.hcl`, because Terraform does not allow variables inside a backend block.
  - Tenancy now has a hard dependency: it cannot plan until infra has been applied, and its identity needs read access to infra's state.
  - The output names are an interface. Renaming `resource_group`, `aks_name` or `aks_oidc_issuer_url` in infra breaks tenancy at plan time. They are listed in one place, `tenancy/remote.tf`.
- **CI:** the workflows cannot see the git-ignored file, so an optional repository variable `PLATFORM_TFVARS` holds the same contents and is written to `platform.tfvars` before each plan. Required values (subscription, GitHub owner, state storage) also come from the GitHub context and the existing repository variables.
- **Derived instead of duplicated:** the Argo CD repo URL is built from `github_owner` and `github_repo`. Set `gitops_repo_url` only for a non-GitHub remote.
- **At scale:** `terraform_remote_state` gives the reader every output of the other stack. Prefer a narrow, published contract (for example data sources that look resources up by tag, or a small outputs-only module) so one stack cannot read more than it needs.
