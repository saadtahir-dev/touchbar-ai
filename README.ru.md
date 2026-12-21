# TouchBar AI Limits

[English](README.md) · Русский

**Лимиты Claude, Codex и Cursor в строке меню Мака и на Touch Bar.** Сколько осталось и когда сбросится, видно одним взглядом. Нет Touch Bar? Панель в строке меню работает и без него. macOS 15 или новее, Apple Silicon или Intel.

<p>
  <img src="docs/screens/panel-dark.png" width="360" alt="Панель в строке меню: лимиты Claude, Codex и Cursor и выбор слоя Touch Bar">
  <img src="docs/screens/panel-light.png" width="360" alt="Та же панель в светлой теме на Маке без Touch Bar">
</p>

_На снимках примеры данных._

## Панель в строке меню

Нажмите значок AI в строке меню; нажатие в любом другом месте закрывает панель. Для каждого инструмента показано, сколько процентов осталось и когда сброс. Справа вверху кнопка обновления, слева выход и настройки (язык, подключение Cursor). На Маке с Touch Bar внизу можно выбрать слой или «Выкл.». Пока панель открыта, слой на Touch Bar скрыт.

## Слои Touch Bar

Штатный Touch Bar остаётся как есть, в Control Strip появляется кнопка AI (буква A с полоской):

![Штатный Touch Bar с кнопкой AI в Control Strip](docs/screens/normal.png)

Нажатие открывает слой, следующие меняют слои по кругу: AI → Status → Apps → AI. Крестик возвращает обычный Touch Bar. Приложение всегда запускается в обычном режиме. Язык берётся из системы (25 языков).

**AI.** Один инструмент показан сразу со своими лимитами. Если их несколько, видны значки: нажатие на значок открывает лимиты рядом, нажатие на лимиты открывает приложение.

![Слой AI: три значка](docs/screens/ai-tools.png)
![Слой AI: открыты лимиты Claude](docs/screens/ai-tools-open.png)

**Status.** Курсы на ваш выбор (по умолчанию BTC и EUR/USD), VPN, свободное место на диске, температура и погода. Батарея видна только при работе от неё.

![Слой Status](docs/screens/status.png)
![Слой Status при работе от батареи](docs/screens/status-battery.png)

**Apps.** Значки приложений, нажатие открывает приложение.

![Слой Apps](docs/screens/apps.png)

## Установка

Нужны: Node.js 18+ (с nodejs.org, Homebrew или любой в `PATH`; либо путь в `TBL_NODE`) и Command Line Tools (`xcode-select --install`).

Готовая сборка из последнего релиза, без компиляции:

```bash
cd ~/Downloads
curl -fLO https://github.com/saadtahir-dev/touchbar-ai-limits/releases/latest/download/touchbar-layers.zip
unzip -oq touchbar-layers.zip && cd touchbar-layers && ./scripts/install.sh
```

Приложение подписано ad‑hoc, но не заверено Apple: если скачать архив браузером, macOS может не дать его запустить, поэтому скачивайте командой выше. Из исходников:

```bash
git clone https://github.com/saadtahir-dev/touchbar-ai-limits.git
cd touchbar-ai-limits
./scripts/install.sh
```

Повторный запуск обновляет программу и не трогает вашу раскладку `profiles.json` и настройки (`--reset-profiles` вернёт стандартную раскладку). Если кнопки AI нет в Control Strip, проверьте: Системные настройки → Клавиатура → Настройки Touch Bar → Показывать Control Strip.

Если стояла старая версия (с кнопками Fn), при первой установке настройки Touch Bar один раз возвращаются, а её быстрые действия удаляются (чужие остаются). Чтобы вернувшиеся настройки подействовали, выполните `sudo pkill TouchBarServer` (скрипт сам `sudo` не запускает).

Для лимитов Claude один раз войдите в Claude Code (`~/.local/bin/claude` в Терминале) с подпиской Claude Pro или Max. Раз в 5 минут (и раз в минуту, пока открыт Claude Code или приложение Claude) их сообщает команда `claude -p /usage`: она учитывает и claude.ai, и другие устройства и не расходует лимит.

Cursor подключается по желанию: «Подключить Cursor…» в панели в строке меню, затем вход в браузере. Раз в 20 минут программа открывает экран `/usage` в официальной программе Cursor для командной строки; запросы моделям не отправляются, токены не читаются.

Погода: по умолчанию в Open‑Meteo отправляются координаты города из `settings.json`. Если включить `location.auto`, отправляются координаты вашего места, округлённые до 0,1° (около 11 км). Чтобы не отправлять ничего, уберите плитки погоды из слоя Status.

## Настройка слоёв

Свои копии лежат в `~/Library/Application Support/touchbar-layers/`, обновления не затирают то, что вы изменили. В `profiles.json` курсы задаются плитками `value`: `"source": "crypto:ETH"` (цена монеты в долларах), `"source": "fx:EUR/USD"` (любая пара валют). Приложения, которых нет на Маке, пропускаются. Температура и время показываются в формате системы. Слой AI задаётся одной плиткой `tools`; прежние `quota` и `appIcon` тоже работают. После правки закройте слой и откройте его снова из обычного режима. Подробнее с примерами в английском README.

## Полный откат

```bash
./scripts/uninstall.sh --dry-run   # показать, что будет сделано
./scripts/uninstall.sh             # удалить
```

Откат удаляет фоновые процессы, приложение, настройки, кэш, журналы,
строку состояния Claude Code и команду `claude`. Не трогает Node.js, вход в Claude Code и разрешение на геолокацию
(его можно снять в Системных настройках → Конфиденциальность и безопасность → Службы геолокации).

## Как это устроено

- `TouchBarLayers.app` (Swift) добавляет кнопку AI в Control Strip и рисует слои через закрытый API Touch Bar. Настройки macOS для Touch Bar и Fn не меняет.
- `ai-quota.mjs` (Node) раз в 5 минут собирает Codex (через `codex app-server`), курсы и погоду. Пишет кэш в `~/Library/Caches/touchbar-layers`.
- Claude: раз в 5 минут `claude -p /usage`, а пока открыт Claude Code или приложение Claude, раз в минуту; а пока вы работаете в Claude Code, его строка состояния (`scripts/claude-statusline.mjs`) сохраняет только проценты и время сброса. Связку ключей и токены программа не трогает.
- Настройки: `~/Library/Application Support/touchbar-layers/` (`profiles.json`, `settings.json`).
- Тесты: `node --test test/*.test.mjs`.

## Авторы

Проект начался как форк [TouchBar Layers](https://github.com/Genesius001/touchbar-layers), автор оригинала [Genesius001](https://github.com/Genesius001). Эту версию ведёт [Saad Tahir](https://github.com/saadtahir-dev); о её ошибках пишите [сюда](https://github.com/saadtahir-dev/touchbar-ai-limits/issues). На Маке программа по-прежнему называется TouchBar Layers и заменяет оригинал; чтобы вернуться, установите оригинал командой `./scripts/install.sh --reset-profiles`.
