#!/bin/bash
# Установка TouchBar Layers. Повторный запуск безопасен: обновляет файлы, свои настройки не трогает.
# Штатный Touch Bar остаётся как есть: приложение только добавляет кнопку AI в Control Strip.
#
#   ./scripts/install.sh                    установить или обновить (изменённую вами раскладку profiles.json не трогает)
#   ./scripts/install.sh --reset-profiles   заодно вернуть стандартную раскладку из config/
#
# Что ставится (всё только в домашней папке пользователя):
#   ~/Library/Application Support/touchbar-layers/   приложение, рабочая копия сборщика, настройки
#   ~/Library/LaunchAgents/com.touchbarlayers.*.plist   автозапуск: приложение, сборщик, проверка Claude
#   ~/.local/bin/claude                                 команда для Claude Code из приложения Claude
#   ~/.claude/settings.json → statusLine                строка состояния Claude Code (остаток лимитов)
#   ~/.claude/settings.json, ~/.codex/hooks.json, ~/.gemini/config/hooks.json, ~/.cursor/hooks.json   hooks for sessions, only once connected in the panel
# Если стояла старая версия (кнопки Fn), её настройки Touch Bar и кнопки Fn один раз откатываются (restore-touchbar.sh).
# Откат: ./scripts/uninstall.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SUPPORT="$HOME/Library/Application Support/touchbar-layers"
RUNTIME="$SUPPORT/runtime"
APP="$SUPPORT/TouchBarLayers.app"
AGENTS="$HOME/Library/LaunchAgents"
# Node.js: TBL_NODE, затем обычные места установки, затем PATH.
NODE="${TBL_NODE:-}"
if [ -z "$NODE" ]; then
  for c in "$HOME/.local/node/bin/node" /opt/homebrew/bin/node /usr/local/bin/node; do [ -x "$c" ] && { NODE="$c"; break; }; done
fi
[ -n "$NODE" ] || NODE="$(command -v node || true)"
# Готовое приложение из релиза (prebuilt/) ставим без сборки; иначе собираем из исходников.
PREBUILT="$ROOT/prebuilt/TouchBarLayers.app"
# Use the ready-made app only if it has code for this Mac's chip (Apple Silicon or Intel); otherwise build it here.
. "$ROOT/scripts/arch.sh"
USE_PREBUILT=0
if [ -d "$PREBUILT" ] && app_runs_here "$PREBUILT"; then USE_PREBUILT=1; fi
UIDN="$(id -u)"
TBL_RES="$ROOT/app/Resources"; . "$ROOT/scripts/l10n.sh"
say() { printf '• '; t "$@"; }

[ -n "$NODE" ] && [ -x "$NODE" ] || { t need "Node.js 18+ (nodejs.org, TBL_NODE)" >&2; exit 1; }
[ -x /usr/bin/python3 ] || { t need "python3 (Xcode Command Line Tools)" >&2; exit 1; }
[ "$USE_PREBUILT" = 1 ] || command -v swiftc >/dev/null || { t need "swiftc (Xcode Command Line Tools)" >&2; exit 1; }

mkdir -p "$SUPPORT/bin" "$SUPPORT/probe" "$AGENTS" "$HOME/Library/Logs"

# 1. Приложение.
say app
if [ "$USE_PREBUILT" = 1 ]; then
  rm -rf "$APP.new" && cp -R "$PREBUILT" "$APP.new"
else
  "$ROOT/scripts/build-app.sh" >/dev/null
  rm -rf "$APP.new" && cp -R "$ROOT/build/TouchBarLayers.app" "$APP.new"
fi

# 2. Рабочая копия сборщика и скриптов (папку проекта после установки можно двигать).
say files
rm -rf "$RUNTIME.new" && mkdir -p "$RUNTIME.new/scripts" "$RUNTIME.new/config"
cp -R "$ROOT/ai-quota.mjs" "$ROOT/lib" "$RUNTIME.new/"
cp "$ROOT/config/settings.json" "$ROOT/config/profiles.json" "$RUNTIME.new/config/"
cp "$ROOT"/scripts/{claude-statusline.mjs,claude-cli.sh,l10n.sh,cursor-usage.py,cursor-connect.sh,session-hook.mjs,session-hooks-setup.mjs} "$RUNTIME.new/scripts/"
cp "$ROOT/scripts/claude-statusline.mjs" "$SUPPORT/bin/"
[ -f "$SUPPORT/settings.json" ] || cp "$ROOT/config/settings.json" "$SUPPORT/settings.json"
# Свою раскладку не затираем: стандартную кладём, только если своей нет (или по --reset-profiles).
# A layout that still equals the default of the installed version was never edited, so it gets the new default.
if [ ! -f "$SUPPORT/profiles.json" ] || [ "${1:-}" = "--reset-profiles" ] || cmp -s "$RUNTIME/config/profiles.json" "$SUPPORT/profiles.json"; then cp "$ROOT/config/profiles.json" "$SUPPORT/profiles.json"; fi

# 3. Останавливаем старые агенты, подменяем файлы, запускаем заново.
#    Если дальше что-то сломается, агенты всё равно поднимутся (trap), чтобы Touch Bar не остался без приложения.
# Какие агенты запускать. Проверку Claude включаем, только если строка состояния Claude Code наша (см. шаг 5).
AGENT_LIST="quota app"
start_agents() {
  for a in $AGENT_LIST; do
    launchctl enable "gui/$UIDN/com.touchbarlayers.$a" 2>/dev/null || true # агент мог быть отключён раньше, тогда bootstrap падает
    launchctl bootstrap "gui/$UIDN" "$AGENTS/com.touchbarlayers.$a.plist" 2>/dev/null || true
  done
}
# Проверяем, что агенты действительно запущены: иначе сообщаем об ошибке и выходим с ненулевым кодом.
# Загружен ещё не значит работает: процесс может падать при каждом запуске (например, приложение собрано
# не для этого чипа), и launchd тогда держит его в «spawn scheduled». Долгоживущие агенты ждём до 5 с.
verify_agents() {
  local bad="" a i s st
  for a in $AGENT_LIST; do
    st=""
    for i in 1 2 3 4 5 6 7 8 9 10; do
      s="$(launchctl print "gui/$UIDN/com.touchbarlayers.$a" 2>/dev/null)" || break
      [[ "$s" =~ state\ =\ ([a-z\ ]+) ]] && st="${BASH_REMATCH[1]}"  # первая строка state — состояние самой задачи
      if [ "$st" = running ]; then break; fi
      sleep 0.5
    done
    if [ -z "$s" ]; then
      bad="$bad $a"
    elif [ "$st" != running ]; then
      bad="$bad $a"
      if [[ "$s" =~ last\ exit\ code\ =\ ([0-9]+(:\ [A-Z_]+)?) ]]; then bad="$bad (launchd: last exit code ${BASH_REMATCH[1]})"; fi
    fi
  done
  if [ -n "$bad" ]; then
    t agents_failed "$bad" "~/Library/Logs/touchbar-layers-*.log" >&2
    return 1
  fi
}
trap 't install_error >&2; start_agents' ERR
AGENT_LIST="quota app"  # если что-то сломается до шага 5, поднимем то, что было
for a in app quota claude-probe; do launchctl bootout "gui/$UIDN/com.touchbarlayers.$a" 2>/dev/null || true; done
rm -rf "$APP" "$RUNTIME"; mv "$APP.new" "$APP"; mv "$RUNTIME.new" "$RUNTIME"

render() { sed -e "s#__NODE__#$NODE#g" -e "s#__DIR__#$RUNTIME#g" -e "s#__APP__#$APP#g" -e "s#__HOME__#$HOME#g" "$1" > "$2"; }
for a in app quota; do render "$ROOT/com.touchbarlayers.$a.plist" "$AGENTS/com.touchbarlayers.$a.plist"; done

# 4. Миграция со старой версии: возвращаем настройки Touch Bar и убираем кнопки Fn, один раз.
#    Приложение уже остановлено (шаг 3): при запуске оно переписывает эти настройки.
if [ -f "$SUPPORT/quick-actions.json" ]; then
  /bin/bash "$ROOT/scripts/restore-touchbar.sh"
  rm -f "$SUPPORT/quick-actions.json" "$SUPPORT/state.json" "$SUPPORT/bin/tbl-switch.sh"
fi

# 5. Команда claude и строка состояния Claude Code.
CL="$HOME/.local/bin/claude"
if [ ! -e "$CL" ] || grep -q "touchbar-layers\|Claude Code, который уже лежит" "$CL" 2>/dev/null; then
  mkdir -p "$HOME/.local/bin"; cp "$ROOT/scripts/claude-cli.sh" "$CL"; chmod +x "$CL"
fi
# Необязательный шаг: если настройки Claude Code повреждены или строка состояния чужая, её не трогаем:
# лимиты Claude всё равно приходят из `claude -p /usage`.
CLAUDE_RC=0
/usr/bin/python3 -I - "$NODE" "$SUPPORT/bin/claude-statusline.mjs" <<'PY' || CLAUDE_RC=$?   # "||" keeps the ERR trap quiet; "set +e" does not
import json, os, sys, shutil
p = os.path.expanduser('~/.claude/settings.json')
d = json.load(open(p)) if os.path.exists(p) else {}
cmd = f'"{sys.argv[1]}" "{sys.argv[2]}"'
cur = (d.get('statusLine') or {}).get('command', '')
if cur and 'touchbar-layers' not in cur:
    sys.exit(3)
elif cur != cmd:
    if os.path.exists(p) and not os.path.exists(p + '.tbl-backup'): shutil.copy(p, p + '.tbl-backup')
    os.makedirs(os.path.dirname(p), exist_ok=True)
    d['statusLine'] = {'type': 'command', 'command': cmd}
    json.dump(d, open(p, 'w'), indent=2)
    sys.exit(4)
PY
rm -f "$AGENTS/com.touchbarlayers.claude-probe.plist" # older versions checked Claude with a real request
case $CLAUDE_RC in
  0) ;;
  4) say status_ok ;;
  3) say status_busy ;;
  *) say status_fail "~/.claude/settings.json" ;;
esac
# Session hooks are added only when the user connects sessions in the panel; an update refreshes them. A tool whose settings cannot be read is skipped.
HOOKED="$("$NODE" "$RUNTIME/scripts/session-hooks-setup.mjs" refresh "$NODE")" || true
[ -z "$HOOKED" ] || say hooks_ok "$HOOKED"
case "$HOOKED" in *Codex*) say hooks_codex ;; esac

# 6. Запуск.
trap - ERR
start_agents
verify_agents || exit 1
say done
