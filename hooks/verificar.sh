#!/usr/bin/env bash
# Hook Stop: lanza la verificación del proyecto si el turno ha cambiado algo desde la última pasada.
# Si falla, sale con 2: Claude ve el error y sigue trabajando en vez de dar la tarea por hecha.
# Se activa con .claude/harness.json en el proyecto:
#   { "verify": "pnpm typecheck && pnpm test", "paths": ["src", "packages"] }
# "paths" es opcional (por defecto, todo el repo). Sin "verify", no hace nada.
set -u
input=$(cat)
# Segunda vuelta tras un fallo: no encadenar bucles.
[ "$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)" = true ] && exit 0

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
conf=.claude/harness.json
[ -f "$conf" ] || exit 0
verify=$(jq -r '.verify // empty' "$conf" 2>/dev/null)
[ -n "$verify" ] || exit 0
mapfile -t paths < <(jq -r '.paths // ["."] | .[]' "$conf")

# Huella de lo tocado (diff + no rastreados). Se guarda dentro de .git para no ensuciar el repo.
# ponytail: sin git no hay huella y se verifica en cada parada.
if gitdir=$(git rev-parse --git-dir 2>/dev/null); then
  estado="$gitdir/harness-verificado"
  huella=$( { git diff HEAD -- "${paths[@]}"
             git ls-files -o --exclude-standard -- "${paths[@]}"   # nombres: un fichero vacío también cuenta
             git ls-files -o --exclude-standard -z -- "${paths[@]}" | xargs -0 -r cat; } 2>/dev/null | git hash-object --stdin)
  [ "$huella" = "$(cat "$estado" 2>/dev/null)" ] && exit 0
fi

salida=$(bash -c "$verify" 2>&1)
if [ $? -ne 0 ]; then
  { echo "La verificación ($verify) falla; arréglalo antes de terminar:"; printf '%s\n' "$salida" | tail -40; } >&2
  exit 2
fi
[ -n "${estado:-}" ] && echo "$huella" > "$estado"
exit 0
