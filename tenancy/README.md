# tenancy stack (Day 3)

Reads `../teams/*.yaml` and builds everything a team needs. Files starting with `_` are ignored.

| File | What it does |
|---|---|
| `remote.tf` | Reads the infra stack's outputs (resource group, cluster name, OIDC issuer) from its remote state |
| `locals.tf` | Turns the team files into maps: one entry per team, one per team and environment |
| `azure.tf` | Per team: managed identity, Key Vault, role assignment. Per namespace: federated credential for workload identity. Also the input checks. |
| `kubernetes.tf` | Namespaces, the baseline chart in each, and the Argo CD projects and bootstrap Applications |
| `charts/team-baseline/` | Quota, default limits, network policies, service account, optional RBAC, baseline alerts and a Grafana dashboard |

State key: `tenancy.tfstate` (its own state, separate from every other stack).

## Order of stacks
`bootstrap`, then `infra` (which also installs Argo CD), let Argo CD sync the add-ons, then `tenancy`.
This stack cannot plan until `infra` has been applied, because it reads that stack's outputs. It also needs Argo CD and the monitoring add-on (`PrometheusRule` CRD) running in the cluster.

## Settings
There is no variables file here. Everything comes from `../platform.tfvars` (the one file for all stacks), plus the `infra` outputs.
The values it needs from that file: `subscription_id`, `prefix`, `github_owner` and the three `tfstate_*` values.

## Try it
```bash
terraform init -backend-config=../backend.hcl -backend-config="key=tenancy.tfstate"
terraform plan -var-file=../platform.tfvars      # with no team files this plans nothing
```
Then copy `../teams/_template.yaml` to `../teams/<team>.yaml` and plan again to see what the team gets.

See `../docs/decisions.md` (entries 8 to 14) for the design choices and the known gaps.
