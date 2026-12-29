# ---------------------------------------------------------------------------
# Argo CD. Terraform installs this one thing. Argo CD then installs everything
# else that runs in the cluster (Kyverno, ingress, monitoring) from Git.
#
# It lives in this stack on purpose: one apply builds the cluster and hands it to Argo CD.
# The trade-off (providers configured from a resource in the same stack) is in
# docs/decisions.md, entry 2.
# ---------------------------------------------------------------------------
locals {
  # Defaults to this platform repo on GitHub. Set gitops_repo_url only for a non-GitHub remote.
  gitops_repo_url = coalesce(var.gitops_repo_url, "https://github.com/${var.github_owner}/${var.github_repo}.git")
}

resource "helm_release" "argocd" {
  name             = "argocd"
  namespace        = "argocd"
  create_namespace = true
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.argocd_chart_version

  atomic  = true # roll back automatically if the install fails
  timeout = 600

  values = [file("${path.module}/values/argocd.yaml")]

  depends_on = [azurerm_kubernetes_cluster.main]
}

# ---------------------------------------------------------------------------
# Root Application ("app of apps"). It points Argo CD at gitops/addons, where one
# Application manifest per add-on lives. Adding an add-on is a pull request, not a
# Terraform change.
#
# Created through the argocd-apps chart instead of a kubernetes_manifest resource,
# because kubernetes_manifest needs the Application CRD to exist at plan time, and
# that CRD is installed by the release above in the same apply.
# ---------------------------------------------------------------------------
resource "helm_release" "root_app" {
  name       = "platform-root"
  namespace  = "argocd"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.argocd_apps_chart_version

  atomic  = true
  timeout = 300

  values = [yamlencode({
    applications = {
      platform-addons = {
        namespace = "argocd"
        project   = "default"
        source = {
          repoURL        = local.gitops_repo_url
          targetRevision = var.gitops_revision
          path           = var.gitops_addons_path
          directory      = { recurse = true }
        }
        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }
        syncPolicy = {
          automated = {
            prune    = true # remove add-ons deleted from Git
            selfHeal = true # undo manual changes in the cluster
          }
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}
