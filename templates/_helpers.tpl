{{- define "argocd-admin.name" -}}
{{- default .Chart.Name .Values.global.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "argocd-admin.fullname" -}}
{{- if .Values.global.fullnameOverride -}}
{{- .Values.global.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- include "argocd-admin.name" . -}}
{{- end -}}
{{- end -}}

{{- define "argocd-admin.labels" -}}
app.kubernetes.io/name: {{ include "argocd-admin.name" . }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- with .Values.global.commonLabels }}
{{ toYaml . }}
{{- end }}
{{- end -}}

{{- define "argocd-admin.matchLabels" -}}
{{- $labels := default (dict) .labels -}}
{{- $selector := default (dict) .selector -}}
{{- $matched := true -}}
{{- range $key, $value := $selector -}}
  {{- if ne (get $labels $key) $value -}}
    {{- $matched = false -}}
  {{- end -}}
{{- end -}}
{{- if $matched }}true{{ else }}false{{ end -}}
{{- end -}}

{{- define "argocd-admin.ruleMatchesCluster" -}}
{{- $clusterName := .clusterName -}}
{{- $cluster := default (dict) .cluster -}}
{{- $rule := default (dict) .rule -}}
{{- if $rule.all -}}
true
{{- else if hasKey (default (dict) $rule.clusters) $clusterName -}}
{{- if get (default (dict) $rule.clusters) $clusterName -}}true{{ else }}false{{ end -}}
{{- else if $rule.selector -}}
{{- include "argocd-admin.matchLabels" (dict "labels" $cluster.labels "selector" $rule.selector) -}}
{{- else -}}
false
{{- end -}}
{{- end -}}

{{- define "argocd-admin.projectName" -}}
{{- $root := .root -}}
{{- $orgName := .orgName -}}
{{- printf "%s-%s" (include "argocd-admin.fullname" $root) $orgName | lower | replace "_" "-" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "argocd-admin.repoExternalSecretName" -}}
{{- $root := .root -}}
{{- $repoName := .repoName -}}
{{- printf "%s-%s" (include "argocd-admin.fullname" $root) $repoName | lower | replace "_" "-" | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "argocd-admin.repoTargetName" -}}
{{- . | lower | replace "_" "-" | trunc 63 | trimSuffix "-" -}}
{{- end -}}
