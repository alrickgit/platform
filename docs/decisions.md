# Decisions

A running log of why things are built this way. Interviewers ask "why", so keep this honest and
update it as you learn. Each entry: the choice, the reason, the trade-off, what you would change at scale.

## 1. Two Terraform stacks (`infra` and `tenancy`)
- **Choice:** `infra` builds the cluster and add-ons. `tenancy` reads `teams/*.yaml` and builds per-team resources.
- **Why:** the tenancy stack needs a cluster that already exists, and team changes should never risk the cluster.
- **Trade-off:** two states and two pipelines to run.

## 2. Terraform builds all infrastructure, including add-ons
- **Choice:** Argo CD, Kyverno, ingress and monitoring are installed with Terraform. Argo CD deploys only team workloads.
- **Why:** one tool and one workflow for everything the platform owns.
- **Trade-off:** some teams let Argo reconcile add-ons too. Be ready to explain why this line was drawn here.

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
- AKS uses the Free tier and local accounts are enabled.
- Registry is Basic with the admin account off.
