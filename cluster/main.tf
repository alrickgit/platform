data "azurerm_kubernetes_cluster" "main" {
  name                = var.aks_cluster_name
  resource_group_name = var.resource_group_name
}

# ---------------------------------------------------------------------------
# Argo CD. Terraform installs this one thing. Argo CD then installs everything
# else that runs in the cluster (Kyverno, ingress, monitoring) from Git.
# ---------------------------------------------------------------------------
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
          repoURL        = var.gitops_repo_url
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
