# ---------------------------------------------------------------------------
# Namespaces, one per team and environment
# ---------------------------------------------------------------------------
resource "kubernetes_namespace_v1" "team_env" {
  for_each = local.team_envs

  metadata {
    name = each.value.namespace
    labels = {
      "platform.lab/team"                  = each.value.team
      "platform.lab/environment"           = each.value.env
      "pod-security.kubernetes.io/enforce" = "baseline"
    }
    annotations = {
      "platform.lab/owners" = join(",", local.teams[each.value.team].owners)
    }
  }

  depends_on = [terraform_data.team_checks]
}

# ---------------------------------------------------------------------------
# Baseline objects inside each namespace: quota, default limits, network rules,
# service account for workload identity, optional RBAC, alerts and a dashboard.
# ---------------------------------------------------------------------------
resource "helm_release" "baseline" {
  for_each = local.team_envs

  name      = "team-baseline"
  namespace = kubernetes_namespace_v1.team_env[each.key].metadata[0].name
  chart     = local.chart_dir

  atomic  = true
  timeout = 300

  values = [yamlencode({
    team                = each.value.team
    environment         = each.value.env
    ownerEmails         = local.teams[each.value.team].owners
    quota               = local.teams[each.value.team].quota
    workloadIdentity    = { clientId = azurerm_user_assigned_identity.team[each.value.team].client_id }
    rbac                = { groupObjectId = local.teams[each.value.team].rbac_group }
    ingressNamespace    = var.ingress_namespace
    monitoringNamespace = var.monitoring_namespace
    chartChecksum       = local.chart_checksum
  })]

  depends_on = [azurerm_federated_identity_credential.team_env]
}

# ---------------------------------------------------------------------------
# Argo CD side of onboarding, one release per team using the argocd-apps chart:
#   * <team>-bootstrap project: may only create Application objects, in the argocd namespace.
#   * <team> project: may deploy from the team's repo into the team's namespaces only, no
#     cluster-scoped resources, and may not touch quotas, network policies or RBAC.
#   * one bootstrap Application per environment that follows argocd/<env> in the team repo.
# ---------------------------------------------------------------------------
resource "helm_release" "argocd_team" {
  for_each = local.teams

  name       = "team-${each.key}-argocd"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version

  atomic  = true
  timeout = 300

  values = [yamlencode({
    projects = {
      "${each.key}-bootstrap" = {
        namespace                  = "argocd"
        description                = "Team ${each.key}: may only create Application objects in the argocd namespace"
        sourceRepos                = [each.value.repo_url]
        destinations               = [{ server = "https://kubernetes.default.svc", namespace = "argocd" }]
        clusterResourceWhitelist   = []
        namespaceResourceWhitelist = [{ group = "argoproj.io", kind = "Application" }]
      }
      (each.key) = {
        namespace                = "argocd"
        description              = "Team ${each.key}: workloads in the team's own namespaces only"
        sourceRepos              = [each.value.repo_url]
        destinations             = [for env in each.value.environments : { server = "https://kubernetes.default.svc", namespace = "${each.key}-${env}" }]
        clusterResourceWhitelist = []
        namespaceResourceBlacklist = [
          { group = "", kind = "ResourceQuota" },
          { group = "", kind = "LimitRange" },
          { group = "networking.k8s.io", kind = "NetworkPolicy" },
          { group = "rbac.authorization.k8s.io", kind = "Role" },
          { group = "rbac.authorization.k8s.io", kind = "RoleBinding" },
        ]
      }
    }
    applications = {
      for env in each.value.environments : "${each.key}-${env}-bootstrap" => {
        namespace = "argocd"
        project   = "${each.key}-bootstrap"
        source = {
          repoURL        = each.value.repo_url
          targetRevision = var.team_repo_revision
          path           = "argocd/${env}"
          directory      = { recurse = true }
        }
        destination = { server = "https://kubernetes.default.svc", namespace = "argocd" }
        syncPolicy  = { automated = { prune = true, selfHeal = true } }
      }
    }
  })]
}
