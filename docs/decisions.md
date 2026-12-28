# Decisions

A running log of why things are built this way. Interviewers ask "why", so keep this honest and
update it as you learn. Each entry: the choice, the reason, the trade-off, what you would change at scale.

## 1. Four Terraform stacks, each with its own state
- **Choice:** `bootstrap` (state storage and CI identity), `infra` (Azure resources), `cluster` (Argo CD and the root Application), `tenancy` (per-team resources from `teams/*.yaml`).
- **Why:** each stack depends on the one before it. The helm provider needs a cluster that already exists, and team changes should never be able to touch the cluster or Argo CD itself.
- **Trade-off:** four states and more pipelines to run. A single stack would be simpler but would fight Terraform's provider ordering rules.

## 2. Terraform installs Argo CD, Argo CD installs the rest (changed 2026-12-28)
- **Choice:** Terraform installs Argo CD and one root Application. Everything else that runs in the cluster (Kyverno, Traefik, kube-prometheus-stack) is an Application manifest in `gitops/addons/`, reconciled by Argo CD. Terraform still builds all Azure infrastructure.
- **Why:** it is the standard bootstrap pattern. Add-on versions and values live in Git, so an upgrade is a pull request with a diff, drift is corrected automatically, and adding an add-on needs no Terraform run.
- **Replaces:** the earlier decision to install every add-on with `helm_release`. That kept one tool in charge but made add-on changes a Terraform apply and hid drift.
- **Trade-off:** two tools now own cluster state, so the boundary has to be clear: Terraform owns Azure resources and the Argo CD install, Argo CD owns everything in `gitops/`. Argo CD is not managing itself yet (a later improvement is to adopt its own release into GitOps).
- **Root Application is created with the argocd-apps chart**, not `kubernetes_manifest`, because that resource needs the Application CRD at plan time and the CRD is installed in the same apply.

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
- AKS uses the Free tier and local accounts are enabled. The `cluster` stack authenticates with the cluster's local admin certificate. Move to Entra ID login (kubelogin) and disable local accounts.
- Registry is Basic with the admin account off.
- Grafana keeps the chart's default admin credentials and is reachable only through `kubectl port-forward`. Replace with a Key Vault secret before exposing it.
- Alertmanager is off, Kyverno runs one admission replica, and Argo CD has Dex and notifications disabled, all to fit small nodes. Turn them on as needed.
- The Traefik Service is a `LoadBalancer`, which creates an Azure load balancer and public IP (small hourly cost).
- Argo CD tracks the `main` branch of a public repo with automated sync, prune and self-heal. A private repo needs repository credentials added to Argo CD first.

## 7. Everything is pinned
- Terraform providers use `~>` ranges with committed lock files. Helm charts are pinned to exact versions (Argo CD chart 10.20.14, argocd-apps 2.0.10, Kyverno 3.10.0, Traefik 43.4.0, kube-prometheus-stack 96.11.1 at the time of writing).
- **Why:** upgrades should be deliberate and reviewable. Check release notes before changing a pin.
