#!/usr/bin/env bash
# Coste fijo de cada sesión: lo que Claude Code carga siempre, antes de hacer nada.
# Uso, desde la raíz del proyecto:  medir.sh "nota del cambio"
# Añade una fila a .claude/evals/coste-fijo.tsv y enseña las últimas.
# ponytail: mide bytes y recuentos, no tokens; para comparar antes y después basta.
set -u
proyecto=$(cd "${CLAUDE_PROJECT_DIR:-$PWD}" && pwd)
cd "$proyecto"
cfg=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
# Claude Code guarda la memoria en projects/<ruta con todo lo que no es letra o número cambiado por ->.
# La memoria es por repositorio: sale de la raíz del repo principal (igual desde un subdirectorio
# o un worktree). Sin git, de la carpeta del proyecto.
gd=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) && raiz=${gd%/.git} || raiz=$proyecto
mem="$cfg/projects/$(printf '%s' "$raiz" | sed 's/[^[:alnum:]]/-/g')/memory"

b() { [ $# -eq 0 ] && echo 0 || cat "$@" 2>/dev/null | wc -c; }
existen() { for f; do [ -f "$f" ] && echo "$f"; done; }
mapfile -t ajustes < <(existen "$cfg/settings.json" .claude/settings.json .claude/settings.local.json)

global=$(b "$cfg/CLAUDE.md")
mapfile -t claudes < <(existen CLAUDE.md .claude/CLAUDE.md CLAUDE.local.md)
# Sin CLAUDE.md, Claude Code lee AGENTS.md en su lugar (ajuste «Project instructions» por defecto).
# ponytail: no mira directorios superiores ni el ajuste claude-md-and-agents-md.
[ ${#claudes[@]} -eq 0 ] && mapfile -t claudes < <(existen AGENTS.md)
# Los @fichero que importan también se cargan siempre. ponytail: un nivel, sin imports anidados.
mapfile -t importados < <(for c in "${claudes[@]}"; do
  grep -oE '(^|[[:space:]])@[^[:space:]`]+' "$c" | sed -E 's/^[[:space:]]*@//; s#^~#'"$HOME"'#' \
    | while read -r i; do case $i in /*) r=$i ;; *) r=$(dirname "$c")/$i ;; esac; [ -f "$r" ] && echo "$r"; done
done | sort -u)
local_=$(b "${claudes[@]}" "${importados[@]}")
indice=$(b "$mem/MEMORY.md")
memorias=$(find "$mem" -maxdepth 1 -name '*.md' ! -name MEMORY.md 2>/dev/null | wc -l)
plugins=$(jq -s '[.[].enabledPlugins // {} | to_entries[] | select(.value) | .key] | unique | length' "${ajustes[@]}")
hooks=$(jq -s '[.[].hooks // {} | .[][] | .hooks[]] | length' "${ajustes[@]}")

f=.claude/evals/coste-fijo.tsv
mkdir -p "$(dirname "$f")"
[ -f "$f" ] || printf 'fecha\tclaude_global_b\tclaude_proyecto_b\tmemory_index_b\ttotal_b\tmemorias\tplugins\thooks\tnota\n' > "$f"
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date +%F)" "$global" "$local_" "$indice" \
  $((global + local_ + indice)) "$memorias" "$plugins" "$hooks" "${1:-}" >> "$f"
column -t -s $'\t' "$f" | tail -5
