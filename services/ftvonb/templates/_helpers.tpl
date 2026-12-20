{{- define "ftvonb.labels" -}}
app.kubernetes.io/part-of: ftvonb
app.kubernetes.io/version: {{ .Values.image.version | quote }}
{{- end }}

{{- define "ftvonb.image" -}}
{{ .root.Values.image.repository }}:{{ .component }}-{{ .root.Values.image.version }}
{{- end }}
