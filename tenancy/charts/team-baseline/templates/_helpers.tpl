{{- define "team-baseline.labels" -}}
app.kubernetes.io/managed-by: platform-lab
platform.lab/team: {{ .Values.team | quote }}
platform.lab/environment: {{ .Values.environment | quote }}
{{- end -}}
