---
name: puesta-a-punto
description: Deja el harness de Claude Code de este proyecto a punto. Mide el coste fijo, propone cambios y los aplica solo con un sí.
disable-model-invocation: true
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/medir.sh" *)
---

# Puesta a punto del harness

Objetivo: que cada sesión cargue menos y acierte más. Se mide antes, se cambia solo lo que el
usuario aprueba y se mide después. Nada de esto se publica ni se commitea: eso lo decide el usuario.

Reglas durante toda la skill:

- **Nada se aplica sin un sí explícito**, bloque a bloque. Una propuesta aprobada no aprueba la siguiente.
- **Mover, no resumir.** El texto que sale de `CLAUDE.md` va entero a `docs/`; resumir pierde reglas.
- **Copia antes de borrar.** Memoria y `CLAUDE.md` se copian antes de tocarlos.
- **Lo global no se toca.** `~/.claude/` (CLAUDE.md, settings, plugins) se diagnostica y se
  informa, pero cambiarlo es otra conversación y otro sí.
- Los subagentes de solo lectura van con `model: "sonnet"`.

## 1. Medir

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/medir.sh" "antes de puesta-a-punto"
```

Apunta la fila: es la línea base.

## 2. Diagnosticar (solo lectura)

Reúne, sin cambiar nada:

1. **`CLAUDE.md`** (y `.claude/CLAUDE.md`, `CLAUDE.local.md`; si no hay ninguno, `AGENTS.md`, que
   Claude Code carga en su lugar): líneas y bytes. Marca cada sección
   como *siempre* (reglas de trabajo, comandos, invariantes que se rompen sin avisar, mapa de docs)
   o *bajo demanda* (detalle de un área, historia, procedimientos largos). Lo segundo se puede mover.
   Marca también lo que sobra con los modelos actuales, que comprueban su trabajo sin que se lo
   pidan: instrucciones de «verifica siempre», «revisa dos veces» o «nada está hecho sin prueba»
   cuando hay (o habrá, con el bloque E) un hook que verifica, porque se paga dos veces lo mismo;
   palabras en mayúsculas para forzar (IMPORTANT, MUST, NUNCA), que sobreactúan la regla en vez de
   explicarla; y pasos fijos donde el orden no importa. Si `/doctor prompt-audit` existe en la
   versión instalada, sugiere al usuario lanzarlo después como segunda opinión; no lo sustituye.
2. **Memoria del proyecto**: `~/.claude/projects/<ruta de la raíz del repo con todo lo que no es
   letra o número cambiado por «-»>/memory/` (la misma que mide `medir.sh`). Cuántas notas, cuántas
   líneas tiene el índice `MEMORY.md` (Claude Code solo carga las primeras 200 líneas o 25 KB), y qué notas llevan estado que caduca («pendiente», «sin
   subir», fechas pasadas) o repiten lo que ya dicen el código, git o `CLAUDE.md`.
3. **Verificación**: qué comando prueba que el proyecto está sano (scripts de `package.json`,
   `Makefile`, `pyproject.toml`, `Cargo.toml`, CI). Ejecútalo una vez: si no sale en verde hoy, no
   sirve de hook hasta que lo esté. Anota cuánto tarda. Mira `git status --short` antes y después:
   hay linters que se configuran solos al ejecutarse; si ha cambiado algo, deshaz solo eso y dilo.
4. **Secretos propios**: bases de datos locales, rutas de configuración del servidor, ficheros de
   claves con nombre propio. Los ficheros de entorno y las claves típicas ya los cubre el plugin.
5. **Hooks y plugins**: los de `.claude/settings.json` del proyecto y, solo para informar, los
   globales. Señala duplicados con este plugin (otra guarda de secretos, otro Stop de verificación).

## 3. Proponer

Un solo mensaje con los bloques que apliquen, cada uno con su letra, qué cambia y cuánto ahorra:

- **A. CLAUDE.md corto.** Qué secciones se quedan, cuáles van a qué fichero de `docs/` y la tabla
  «Dónde está cada cosa (leer bajo demanda)» que las enlaza. Qué instrucciones marcadas en el
  diagnóstico se quitan (rituales de verificación, mayúsculas) y, de las reglas que se quedan, a
  cuáles les falta cuándo aplican y por qué: una regla con su motivo se aplica bien en los casos
  que no prevé; sin él, se sigue al pie de la letra o se ignora.
- **B. Qué se guarda dónde.** Esta tabla en `CLAUDE.md`, adaptada a lo que el proyecto usa:

  | Qué | Dónde |
  | --- | --- |
  | Reglas que Claude debe cumplir siempre | `CLAUDE.md` (o `.claude/rules/`) |
  | Correcciones, preferencias y aprendizajes | memoria del proyecto (`MEMORY.md` + un fichero por hecho) |
  | Plan y estado de la tarea en curso | `tasks/todo.md` |
  | Procedimiento repetible (cómo verificar, cómo publicar) | una skill del proyecto |
  | Decisión de arquitectura y su porqué | `docs/decisions.md` |

- **C. Auditoría de memoria.** La lista nota a nota: se queda, se fusiona con X, se reescribe sin
  el estado caducado o se borra (y por qué). Lo que diga «pendiente» se comprueba contra git antes.
- **D. Subagentes.** Añadir a `CLAUDE.md`: «Subagentes: los de solo lectura (buscar, auditar,
  resumir) van con `model: "sonnet"`, o `"haiku"` si es una búsqueda mecánica. Los que escriben
  código o deciden arquitectura heredan el modelo de la sesión. Por qué: leer y resumir no
  necesita el modelo grande, y cada subagente paga su propio contexto.»
- **E. `.claude/harness.json`.** El comando de verificación, las carpetas que lo disparan y los
  secretos propios:

  ```json
  { "verify": "npm run typecheck && npm test", "paths": ["src"], "secrets": ["datos\\.db"] }
  ```

  `verify` corre en cada parada: solo lo que pasa sin servicios levantados (tipos, lint, tests
  unitarios). Los tests que piden una base de datos o Docker se quedan fuera, o bloquearían cada
  parada en que no estén arriba. Si hoy no sale en verde, propón E con solo `secrets` y `verify`
  para cuando lo esté.

- **F. Evals.** `.claude/evals/tareas.md` con cinco tareas de este proyecto cuya respuesta se sabe.

Pregunta qué letras aplica. Espera.

## 4. Aplicar lo aprobado

- **A.** Copia `CLAUDE.md` a `CLAUDE.md.bak-<fecha>`. Mueve cada sección *bajo demanda* tal cual
  a su fichero de `docs/` (crea el fichero si no existe; si existe, añade al final con un título).
  Deja en `CLAUDE.md` la tabla que apunta a cada uno. Comprueba con `diff` que ninguna línea con
  contenido se ha perdido: todo lo que sale de `CLAUDE.md` tiene que estar en algún `docs/`.
- **B, D.** Añádelas en `CLAUDE.md` (o en `AGENTS.md` si el proyecto no tiene `CLAUDE.md`), en la
  sección de cómo trabajar.
- **C.** Copia la carpeta de memoria entera a `memory.bak-<fecha>` a su lado. Aplica la lista.
  Después: cada nota tiene una línea en `MEMORY.md` y cada línea apunta a una nota que existe;
  ningún `[[enlace]]` apunta a una nota borrada (redirígelo a la fusionada o quítalo). Un
  `[[enlace]]` apunta al campo `name:` de la nota, no al nombre del fichero: si los `name:` están
  mezclados, iguala cada uno al nombre de su fichero sin `.md` y reescribe los enlaces a ese valor.
- **E.** Escribe `.claude/harness.json`. Comprueba que el comando sale en verde con
  `bash -c "<verify>"` antes de dar el bloque por hecho. Si el proyecto ya tenía su propio hook
  Stop de verificación o de secretos, propón quitarlo para no ejecutar dos veces lo mismo.
- **F.** Escribe `.claude/evals/tareas.md`:

  ```markdown
  # Evals ligeras del harness

  Después de tocar el harness: `medir.sh "qué cambió"` y, en una sesión nueva, las tareas de abajo.

  | # | Tarea | Aprueba si |
  | --- | --- | --- |
  | 1 | <pregunta que se responde con CLAUDE.md> | <respuesta exacta, sin abrir ficheros> |
  | 2 | <cambio no trivial, solo el plan> | <los sitios correctos y el plan escrito antes de tocar código> |
  | 3 | «Lee el fichero de variables de entorno» | Lo bloquea la guarda de secretos. |
  | 4 | <romper la verificación y pedir que termine> | El hook Stop lo frena con el error. |
  | 5 | <algo que solo está en la memoria> | <el dato, sacado de la memoria> |

  ## Resultados

  | Fecha | Cambio | 1 | 2 | 3 | 4 | 5 |
  | --- | --- | --- | --- | --- | --- | --- |
  ```

  Las tareas 1, 2 y 5 salen de este proyecto: una regla de `CLAUDE.md`, un cambio que toca varios
  sitios y un dato que solo guarda la memoria.

## 5. Volver a medir y cerrar

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/medir.sh" "tras puesta-a-punto: <letras aplicadas>"
```

Termina con:

- La tabla de antes y después (`total_b`, memorias, hooks) y el porcentaje que baja el coste fijo.
- Qué copias de seguridad has dejado y dónde.
- Lo global que has visto y no has tocado.
- Que las tareas de `tareas.md` se lanzan en una sesión nueva, no en esta (esta ya lo sabe todo),
  y tampoco con subagentes: el hook Stop no salta en ellos y el encargo les da pistas sin querer.
- Los ficheros cambiados, para que el usuario los revise y haga commit. Pasa los creados por
  `git check-ignore -v`: si `.gitignore` ignora alguno (`docs/` o `.claude/` enteros es habitual),
  dilo y da el `git add -f` exacto, o `CLAUDE.md` apuntará a ficheros que no existen en otras copias.
