# harness-iqvmedia · plugin para Claude Code

Un harness para [Claude Code](https://code.claude.com): lo que rodea al modelo en cada sesión
(instrucciones, memoria, hooks) puesto a punto para que cargue menos, no dé por hecho lo que no
ha comprobado y no toque secretos.

*English summary at the end.*

## El problema

Cada sesión de Claude Code empieza cargando lo mismo: el `CLAUDE.md` del proyecto, el índice de
la memoria y lo que importen. Con los meses eso crece solo: secciones que se usan una vez al
trimestre, notas de memoria que dicen «pendiente» de algo que se hizo hace semanas, listados que
Claude Code ya genera por su cuenta. Se paga en cada sesión, en contexto y en atención.

Y hay dos fallos que se repiten: el agente da una tarea por terminada sin pasar los tests, y lee
un fichero de entorno porque nadie le dijo que no.

## Resultados

Medido con `scripts/medir.sh` en cuatro proyectos propios, antes y después de pasarles la skill
`puesta-a-punto`. Es el coste fijo: bytes que se cargan en cada sesión antes de hacer nada.

| Proyecto | Qué es | Antes | Después | |
| --- | --- | ---: | ---: | ---: |
| vecindoc | SaaS para comunidades de vecinos (monorepo con API, app y móvil) | 60,0 KB | 14,3 KB | **−76 %** |
| ForjaCMS | CMS para webs estáticas (SvelteKit + Astro) | 38,7 KB | 13,3 KB | **−66 %** |
| seenAI | Visibilidad de marcas en buscadores de IA | 31,3 KB | 14,0 KB | **−55 %** |
| iqvmedia | Mi web (Astro) | 4,4 KB | 4,2 KB | −5 % |

iqvmedia ya estaba sano y la skill lo dijo: desaconsejó tocar su `CLAUDE.md`. No recorta por
recortar.

Por el camino, la memoria pasó de 67 a 51 notas en vecindoc, de 59 a 32 en seenAI y de 12 a 8 en
iqvmedia, comprobando cada «pendiente» contra git antes de borrarlo. Y salieron cosas que no eran
del harness: una regla que mandaba a un fichero inexistente, un `CLAUDE.md` que decía que no
había tests (había 404), un botón que la API rechazaba con 403.

## Instalación

Dentro de Claude Code:

```
/plugin marketplace add ivanqv/claude-harness-iqvmedia
/plugin install harness-iqvmedia@iqvmedia
```

Y en cada proyecto que quieras poner a punto:

```
/harness-iqvmedia:puesta-a-punto
```

Requisitos: `bash` 4 o superior, `jq` y `git`. En Linux y WSL vienen o están a un `apt install`;
en macOS, `brew install bash jq`.

## Qué trae

### Skill `puesta-a-punto`

Mide, diagnostica sin tocar nada y propone cambios en bloques con letra. **No aplica nada sin
un sí**, bloque a bloque:

- **A. `CLAUDE.md` corto.** Lo que hace falta en cada sesión se queda; el detalle de cada área
  se mueve entero a `docs/` (mover, no resumir, y lo comprueba con `diff`) con una tabla que
  dice dónde está cada cosa. Quita lo que ya no ayuda a los modelos actuales (rituales de
  verificación, MAYÚSCULAS para forzar) y pide el porqué de cada regla que se queda.
- **B. Qué se guarda dónde.** Una tabla para que cada tipo de dato tenga un solo sitio: reglas
  fijas en `CLAUDE.md`, correcciones y preferencias en la memoria, plan en `tasks/todo.md`, procedimientos en skills, decisiones en `docs/`.
- **C. Auditoría de memoria.** Con copia previa. Nota a nota: se queda, se fusiona, se reescribe
  sin el estado caducado o se borra. Lo que sigue abierto pasa a un backlog antes de borrar.
  Arregla índice y `[[enlaces]]`.
- **D. Subagentes.** Los de solo lectura, con un modelo más barato.
- **E. `.claude/harness.json`.** Activa los dos hooks para el proyecto.
- **F. Evals.** Cinco tareas del proyecto con respuesta conocida, para notar si el harness
  empeora.

Vuelve a medir y termina con la tabla de antes y después, las copias que ha dejado y lo que hay
que commitear. Lo global (`~/.claude/`) solo lo informa: no lo toca.

Se lanza solo a mano: no ocupa contexto ni se pone a reorganizar un proyecto por su cuenta.

### Hook `Stop`: verificar antes de terminar

Cuando Claude va a cerrar el turno, ejecuta el comando de verificación del proyecto. Si falla,
Claude ve el error y sigue trabajando en vez de dar la tarea por hecha. Solo se ejecuta si algo
ha cambiado desde la última vez que pasó en verde, y no entra en bucle.

**Por qué un hook y no una instrucción.** Los modelos actuales ya comprueban su trabajo sin que
se lo pidan, y una línea de «revisa siempre lo que haces» en `CLAUDE.md` solo añade coste: en
la prueba de Anthropic, un 23 % más por tarea sin ninguna mejora
([Unhobbling agent harnesses](https://claude.dev/blog/unhobbling-agent-harnesses/)). Lo que sí
recomiendan es lo que hace este hook: comprobar el trabajo terminado contra un criterio claro
(el comando del proyecto), devolverle a Claude el fallo concreto y limitar los reintentos. Por
eso la skill propone quitar esas instrucciones cuando el hook está puesto.

### Hook `PreToolUse`: guarda de secretos

Bloquea leer, editar o copiar ficheros de entorno (salvo `.example` y compañía), claves `.pem`,
`.key`, `id_rsa`…, `credentials.json`, `client_secret*.json` de Google, `.netrc` y `.npmrc`, más los que añada cada proyecto. En
la terminal solo bloquea si el comando además lee el fichero: `echo .env >> .gitignore` pasa,
`cat .env` no.

### `scripts/medir.sh`

Añade una fila a `.claude/evals/coste-fijo.tsv` con el coste fijo de la sesión: `CLAUDE.md`
global y del proyecto (con sus `@imports`; `AGENTS.md` si no hay `CLAUDE.md`), índice de memoria, número de notas, plugins y hooks.

## Configuración por proyecto

Sin `.claude/harness.json` los hooks no hacen nada (la guarda de secretos sí: los patrones base
valen para todos). La skill lo crea; a mano sería:

```json
{
  "verify": "pnpm typecheck && pnpm test",
  "paths": ["src", "packages"],
  "secrets": ["datos\\.db", "/etc/mi-app/"]
}
```

| Campo | Qué hace |
| --- | --- |
| `verify` | Comando que tiene que salir en verde antes de terminar. Que sea rápido: corre en cada parada con cambios. |
| `paths` | Carpetas cuyos cambios disparan la verificación. Opcional; por defecto, todo el repo. |
| `secrets` | Expresiones regulares extendidas que la guarda bloquea, además de las de base. |

## Límites

Mejor saberlos antes:

- **La guarda de secretos compara texto.** Una ruta montada por partes en un script se escapa.
  Es una red contra despistes, no un sandbox. Y su mensaje pide no esquivarla, pero es una
  instrucción, no un candado.
- **El hook `Stop` no salta dentro de los subagentes.** Lo hace al terminar la sesión principal.
- **`medir.sh` no cuenta lo que inyectan los plugins** al arrancar la sesión, que puede pesar
  más que todo lo demás. Mide lo que depende del proyecto, y bytes, no tokens: sirve para
  comparar antes y después.
- **Las evals se lanzan a mano** en una sesión nueva. Ni en la misma (ya lo sabe todo) ni con
  subagentes.

## Pruebas

```bash
bash tests/hooks.sh
```

41 casos sobre un repo de usar y tirar, sin frameworks.

## Mantenimiento

Claude Code cambia cada semana. Este plugin se revisa contra su changelog, su documentación y
el blog de Anthropic, y cada cambio llega con el motivo escrito.

## Quién lo hace

[iqvmedia](https://iqvmedia.com), de Iván Quintas. Lo usamos a diario en nuestros propios productos.
Si quieres que pongamos a punto el uso de Claude Code de tu
equipo, o construir algo con IA, escríbenos desde la web.

Licencia [MIT](LICENSE).

---

## English summary

**harness-iqvmedia** is a Claude Code plugin that tunes the harness around the model: what every
session loads, how it verifies its work and which files it must not touch.

- **`puesta-a-punto` skill.** It measures the fixed per-session cost, diagnoses the project and
  proposes changes in lettered blocks that are applied only on your yes. The blocks cover a short
  `CLAUDE.md` with details moved to `docs/`, a memory audit with backup, a cheaper model for
  read-only subagents, per-project config and five evals.
- **Stop hook.** It runs the project's verify command before Claude ends its turn. On failure,
  Claude sees the error and keeps working.
- **PreToolUse hook.** It blocks reading, editing or copying env files, private keys and
  credentials, plus project-specific patterns.
- **`medir.sh`.** It logs the fixed context cost to a TSV, so before and after can be compared.

Results on four of our own projects: −76 %, −66 %, −55 % and −5 % of fixed context per session.
The last project was already lean, and the skill said so.

```
/plugin marketplace add ivanqv/claude-harness-iqvmedia
/plugin install harness-iqvmedia@iqvmedia
/harness-iqvmedia:puesta-a-punto
```

Requires bash 4+, jq and git. The skill speaks Spanish but works on any project. MIT licensed.
Made by [iqvmedia](https://iqvmedia.com).
