# Everything here is pure data shaping: team YAML files in, maps out. No resources.
# Adding a team means adding a file to teams/. Removing the file removes the team's resources.

locals {
  # Files starting with "_" (such as _template.yaml) are examples and are skipped.
  # Note the glob is [^_], not [!_]. Terraform's fileset reads [!_] as "! or _", which matches
  # only the template and silently skips every real team.
  team_files = sort(tolist(fileset(var.teams_dir, "[^_]*.yaml")))

  teams_raw = { for f in local.team_files : yamldecode(file("${var.teams_dir}/${f}")).team => yamldecode(file("${var.teams_dir}/${f}")) }

  # One normalised object per team, with defaults filled in.
  teams = {
    for name, t in local.teams_raw : name => {
      name         = name
      owners       = t.owners
      repo         = try(t.repo, "${name}-app")
      environments = t.environments
      quota        = merge({ cpu = "2", memory = "4Gi", pods = "30" }, try(t.quota, {}))
      rbac_group   = try(t.rbac.groupObjectId, "")
      repo_url     = "https://github.com/${var.github_owner}/${try(t.repo, "${name}-app")}.git"
    }
  }

  # One entry per team and environment, for example "payments-dev".
  team_envs = merge([
    for name, t in local.teams : {
      for env in t.environments : "${name}-${env}" => {
        team      = name
        env       = env
        namespace = "${name}-${env}"
      }
    }
  ]...)

  # Hash of the baseline chart files, so editing the chart upgrades every team release.
  chart_dir      = "${path.module}/charts/team-baseline"
  chart_checksum = sha256(join("", [for f in sort(tolist(fileset(local.chart_dir, "**"))) : filesha256("${local.chart_dir}/${f}")]))

  common_tags = {
    project    = "platform-lab"
    managed_by = "terraform"
    stack      = "tenancy"
  }
}
