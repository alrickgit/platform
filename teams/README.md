# teams

One YAML file per team. A pull request adding a file here is how a team onboards.

Example (illustrative, the schema gets fixed on Day 3):

```yaml
# teams/payments.yaml
team: payments
owners: [alice@example.com]
environments: [dev, prod]
quota: { cpu: "4", memory: 8Gi }
```

CI will validate each file against a JSON Schema before Terraform runs, so a bad file fails the
pull request with a readable message.
