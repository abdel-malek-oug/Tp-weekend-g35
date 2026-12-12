{{/* Nom des ressources Wiki */}}
{{- define "wiki-platform.fullname" -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{/* Image Wiki.js */}}
{{- define "wiki-platform.image" -}}
{{- printf "ghcr.io/requarks/wiki:%s" .Values.image.tag -}}
{{- end -}}

{{/* Labels communs */}}
{{- define "wiki-platform.labels" -}}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{ include "wiki-platform.selectorLabels" . }}
{{- end -}}

{{/* Labels de selection des Pods */}}
{{- define "wiki-platform.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}