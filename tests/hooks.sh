#!/usr/bin/env bash
# Pruebas de los hooks sobre un proyecto de usar y tirar. Uso: bash tests/hooks.sh
set -u
raiz=$(cd "$(dirname "$0")/.." && pwd)
fallos=0
caso() { # caso <nombre> <exit esperado> <exit real>
  if [ "$2" = "$3" ]; then echo "ok   $1"; else echo "FALLO $1 (esperado $2, salió $3)"; fallos=$((fallos+1)); fi
}

# --- verificar.sh ---
p=$(mktemp -d); trap 'rm -rf "$p"' EXIT
cd "$p" && git init -q && git commit -q --allow-empty -m base
v() { echo "${1:-{\}}" | CLAUDE_PROJECT_DIR="$p" "$raiz/hooks/verificar.sh" 2>/dev/null; echo $?; }

caso "sin harness.json no hace nada" 0 "$(v)"
mkdir -p .claude && echo '{"verify":"test ! -f roto"}' > .claude/harness.json
caso "verificación en verde" 0 "$(v)"
touch roto
caso "verificación en rojo bloquea" 2 "$(v)"
caso "stop_hook_active no repite" 0 "$(v '{"stop_hook_active":true}')"
echo '{"verify":"echo corrida >> '"$p"'/.git/corridas"}' > .claude/harness.json
v >/dev/null; v >/dev/null
caso "misma huella no repite" 1 "$(wc -l < .git/corridas)"
echo x > nuevo; v >/dev/null
caso "cambio nuevo vuelve a verificar" 2 "$(wc -l < .git/corridas)"
mkdir src && echo '{"verify":"test ! -f otro","paths":["src"]}' > .claude/harness.json
caso "línea base con paths" 0 "$(v)"
echo y > otro
caso "cambio fuera de paths no verifica" 0 "$(v)"
echo z > src/a
caso "cambio dentro de paths sí verifica" 2 "$(v)"

# --- secretos.sh ---
echo '{"secrets":["datos\\.db"]}' > .claude/harness.json
s() { # s <herramienta> <campo> <valor>
  jq -n --arg t "$1" --arg k "$2" --arg v "$3" '{tool_name:$t, tool_input:{($k):$v}}' \
    | CLAUDE_PROJECT_DIR="$p" "$raiz/hooks/secretos.sh" 2>/dev/null; echo $?
}
bloquea() { caso "bloquea: $1 $3" 2 "$(s "$@")"; }
deja()    { caso "deja:    $1 $3" 0 "$(s "$@")"; }

bloquea Read file_path .env
bloquea Read file_path app/.env.local
bloquea Edit file_path .env.production
bloquea Read file_path certs/server.pem
bloquea Read file_path /home/u/.ssh/id_rsa
bloquea Grep path .env
bloquea Bash command 'cat .env'
bloquea Bash command 'grep KEY app/.env.local'
bloquea Bash command 'cp .env /tmp/x'
bloquea Bash command 'source .env && npm start'
bloquea Bash command '. .env'
bloquea Bash command 'while read l; do :; done < .env'
bloquea Bash command "python3 -c \"print(open('.env').read())\""
bloquea Bash command 'sqlite3 datos.db .tables'
bloquea Read file_path datos.db
bloquea Bash command "$(printf "python3 - <<'PY'\nopen('.env')\nPY")"

deja Read file_path .env.example
deja Bash command 'cat .env.example'
deja Bash command "$(printf "cat > notas.md <<'EOF'\ncopia .env.example a .env y rellena\nEOF")"
deja Bash command 'grep -rn process.env src'
deja Bash command 'echo .env >> .gitignore'
deja Bash command 'git commit -m "ignora .env"'
deja Read file_path /home/u/.ssh/id_rsa.pub
deja Grep pattern process.env
deja Glob pattern '**/.env*'
deja Bash command 'pnpm typecheck && pnpm test'
deja Read file_path src/env.ts
deja Bash command "python3 -c \"rows.sort(key=lambda r: r.key)\""
bloquea Read file_path certs/server.key
bloquea Read file_path data/client_secret_123-abc.apps.googleusercontent.com.json
bloquea Bash command 'cat data/client_secret_x.json'
deja Read file_path src/oauth/client_secret.ts

[ $fallos -eq 0 ] && echo "todo en verde" || { echo "$fallos fallos"; exit 1; }
