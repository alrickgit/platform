# tenancy stack (Day 3)

Reads `../teams/*.yaml` and builds everything a team needs: namespaces per environment, quotas,
RBAC, default-deny network policies, workload identity, an Argo CD AppProject plus a bootstrap
Application, a Grafana folder, a default dashboard and baseline alerts, and the team's app repo
created from the template repo with its own OIDC federation.

Not built yet. This stack needs the `infra` stack applied first, because it talks to the cluster.
It will have its own state file (`tenancy.tfstate`) so team changes never touch the cluster itself.
