# teams

One YAML file per team. A pull request adding a file here is how a team onboards.

1. Copy `_template.yaml` to `<your-team>.yaml` and fill it in.
2. Open a pull request. CI checks the file against `schema.json` and shows the Terraform plan.
3. After merge, the tenancy stack builds the team's space (see `../tenancy`).

Files starting with an underscore are ignored by the platform.

## What a team gets, per environment
- A namespace named `<team>-<environment>` with a resource quota and default container limits
- Ingress closed by default, open to the same namespace, the ingress controller and monitoring
- A `workload` service account linked to the team's managed identity, which can read the team's own Key Vault
- Baseline alerts (crash loops, OOM kills, pods not ready, replica mismatches, CPU throttling, quota nearly full)
- A Grafana dashboard in a folder named after the team
- Two Argo CD projects and one bootstrap Application per environment that follows `argocd/<environment>` in the team's repo

## What the team owns
Everything inside their own repo: the app, its Dockerfile, the Helm chart, and the Argo CD Application manifests under `argocd/<environment>/`.
Applications there must set `project: <team>`.
