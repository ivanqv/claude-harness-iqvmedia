#!/usr/bin/env bash
# Hook PreToolUse: no leer ni tocar secretos.
# Base: ficheros de entorno (salvo .example/.sample/.template/.dist), claves .pem/.key/.p12/.pfx,
# id_rsa y compañía (no .pub), credentials.json, client_secret*.json (OAuth de Google), .netrc y .npmrc. Cada proyecto añade los suyos en
# .claude/harness.json:  { "secrets": ["mi-app\\.db", "/etc/mi-app/"] }  (regex extendidas).
# En Bash solo bloquea si el comando además lee o copia (cat, grep, cp, sqlite3, python…); el
# cuerpo de un heredoc de cat/tee es texto que se escribe, así que no se mira.
# ponytail: coincidencia por texto. Una ruta construida por partes se escapa; es una red contra
# despistes, no un sandbox.
set -u
input=$(cat)
herramienta=$(printf '%s' "$input" | jq -r '.tool_name // empty')

base='(^|[^[:alnum:]_])\.env(\.[[:alnum:]_-]+)?([^[:alnum:]_.-]|$)|\.(pem|key|p12|pfx)([^[:alnum:]_.-]|$)|(^|[^[:alnum:]_])id_(rsa|dsa|ecdsa|ed25519)([^[:alnum:]_.-]|$)|credentials\.json|client_secret[^/[:space:]]*\.json|(^|[^[:alnum:]_])\.(netrc|npmrc)([^[:alnum:]_.-]|$)'
extra=$(jq -r '(.secrets // []) | join("|")' "${CLAUDE_PROJECT_DIR:-.}/.claude/harness.json" 2>/dev/null)

if [ "$herramienta" = Bash ]; then
  objetivo=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' | awk '
    fin != "" { if ($0 ~ "^[ \t]*" fin "[ \t]*$") fin = ""; next }
    { print
      if ($0 ~ /(^|[^[:alnum:]_])(cat|tee)([^[:alnum:]_]|$)/ && match($0, /<<-?[ \t]*["\047]?[A-Za-z_][A-Za-z0-9_]*/)) {
        fin = substr($0, RSTART, RLENGTH); sub(/^<<-?[ \t]*["\047]?/, "", fin) } }')
  lectores='cat|bat|head|tail|less|more|sed|awk|grep|egrep|rg|cut|sort|uniq|strings|xxd|od|hexdump|base64|cp|mv|scp|rsync|tar|zip|source|sqlite3|python|python3|node|deno|bun|ruby|perl|php|vi|vim|nano|xargs|openssl|curl|wget'
  printf '%s' "$objetivo" | grep -qE "(^|[^[:alnum:]_.-])($lectores)([^[:alnum:]_-]|$)|(^|[;&|][[:space:]]*)\.[[:space:]]|<[^<]" || exit 0
  # En código, «.key» es casi siempre una propiedad (item.key), no un fichero: en Bash no cuenta.
  base=${base//pem|key|p12|pfx/pem|p12|pfx}
else
  objetivo=$(printf '%s' "$input" | jq -r '.tool_input | [.file_path?, .notebook_path?, .path?, .glob?] | map(select(. != null)) | join(" ")')
fi

patron="$base${extra:+|$extra}"
# Los ejemplos de entorno se pueden leer: se quitan antes de buscar.
limpio=$(printf '%s' "$objetivo" | sed -E 's/\.env\.(example|sample|template|dist)//g')
if printf '%s' "$limpio" | grep -qE "$patron"; then
  echo "Bloqueado por harness-iqvmedia: la acción toca un secreto. No lo intentes por otra vía (otro comando, un heredoc, un script): si hace falta o crees que es un falso positivo, díselo al usuario y espera." >&2
  exit 2
fi
exit 0
