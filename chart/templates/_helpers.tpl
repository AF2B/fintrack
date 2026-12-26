{{/* Labels of a component. Takes the root and the name of the component. */}}
{{- define "fintrack.labels" -}}
{{ include "fintrack.selector" . }}
app.kubernetes.io/part-of: fintrack
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
helm.sh/chart: {{ .root.Chart.Name }}-{{ .root.Chart.Version }}
{{- end }}

{{/* Labels that never change, because a deployment cannot change its selector. */}}
{{- define "fintrack.selector" -}}
app.kubernetes.io/name: {{ .name }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
{{- end }}

{{/* Address of a service inside the cluster. */}}
{{- define "fintrack.address" -}}
{{ .name }}.{{ .root.Release.Namespace }}.svc.cluster.local:{{ (index .root.Values.services .name).port }}
{{- end }}

{{/* What a container may do: nothing beyond running. */}}
{{- define "fintrack.containerSecurity" -}}
allowPrivilegeEscalation: false
readOnlyRootFilesystem: true
capabilities:
  drop: [ALL]
{{- end }}

{{/* Environment of a service. */}}
{{- define "fintrack.environment" -}}
{{- $service := index .root.Values.services .name -}}
{{- if eq .name "web" }}
- name: GATEWAY_ADDRESS
  value: {{ include "fintrack.address" (dict "root" .root "name" "gateway") }}
{{- else }}
- name: TIME_ZONE
  value: {{ .root.Values.timeZone | quote }}
- name: ENVIRONMENT
  value: production
- name: GOMEMLIMIT
  value: {{ $service.goMemory | quote }}
- name: ADMIN_ADDRESS
  value: {{ printf ":%v" $service.adminPort | quote }}
{{- with .root.Values.sentrySecret }}
- name: SENTRY_DSN
  valueFrom:
    secretKeyRef:
      name: {{ . }}
      key: dsn
{{- end }}
{{- end }}
{{- if eq .name "gateway" }}
- name: IDENTITY_MODE
  value: proxy
- name: FAMILIES
  valueFrom:
    secretKeyRef:
      name: {{ .root.Values.login.secret }}
      key: families
      optional: true
- name: REPORTING_URL
  value: http://{{ include "fintrack.address" (dict "root" .root "name" "reporting") }}
- name: COUPONS_URL
  value: http://{{ include "fintrack.address" (dict "root" .root "name" "coupons") }}
{{- end }}
{{- if has .name (list "gateway" "reporting") }}
- name: GOALS_URL
  value: http://{{ include "fintrack.address" (dict "root" .root "name" "goals") }}
{{- end }}
{{- if has .name (list "gateway" "reporting" "goals") }}
- name: LEDGER_URL
  value: http://{{ include "fintrack.address" (dict "root" .root "name" "ledger") }}
{{- end }}
{{- with $service.databaseSecret }}
- name: DATABASE_URL
  valueFrom:
    secretKeyRef:
      name: {{ . }}
      key: url
{{- end }}
{{- end }}

{{/* Pages of the login proxy, each one with its style inside. */}}
{{- define "fintrack.loginPages" -}}
{{- $style := .Files.Get "login/style.css" -}}
{{- range $page := list "sign_in.html" "error.html" }}
{{ $page }}: |
  {{- $.Files.Get (printf "login/%s" $page) | replace "/* style.css */" $style | nindent 2 }}
{{- end }}
{{- end }}
