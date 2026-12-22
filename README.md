# TouchBar AI Limits

English · [Русский](README.ru.md)

### Your Claude, Codex and Cursor limits, in the Mac menu bar and on the Touch Bar.

See how much of each subscription is left and when it resets, without opening a settings page. Click the AI icon in the menu bar for all of it at once, or keep it on the Touch Bar while you work. No Touch Bar? The menu bar panel works on its own.

Free and open source. No API keys, no Keychain access, no sign-in tokens read, and checking your limits uses none of them.

<p>
  <img src="docs/screens/panel-dark.png" width="360" alt="The menu bar panel: Claude, Codex and Cursor limits with reset times, open sessions and the Touch Bar layer switch">
  <img src="docs/screens/panel-light.png" width="360" alt="The same panel in light mode on a Mac without a Touch Bar">
</p>

![The AI layer on the Touch Bar with Claude's limits open](docs/screens/ai-tools-open.png)

_Pictures show sample data._

---

## What you get

- **Claude**: the 5‑hour and weekly limits of your whole account, including claude.ai and your other devices. Checked every minute while Claude Code or the Claude app is open, every 5 minutes otherwise.
- **Codex**: the weekly limit, and the 5‑hour one on plans that have it.
- **Cursor**: your plan's monthly usage, if you connect it.
- **Open sessions** of Claude Code, Codex, Antigravity and Cursor's command-line tool: which one works, which one waits for you, and one tap to get to it. Allow or deny what Claude Code and Codex ask for, right on the Touch Bar.
- **A menu bar panel** with every limit, its reset time and a refresh button.
- **Four Touch Bar layers**: AI limits, open sessions, a status strip and an app dock. The stock Touch Bar stays as it is, and no macOS Touch Bar or Fn setting is changed.
- **25 languages**, following your system.

## The menu bar panel

Click the AI icon in the menu bar. Click anywhere else to close it.

- **One card per tool**, with percent **left**, a bar and the time each window resets. Tools you don't have are not shown.
- **Sessions**, once connected: every open session with its project folder and state. Click one to go to its terminal.
- **Refresh** at the top right. It spins and says "Updating…" until new numbers arrive.
- **Settings** (gear): language, state icons, and connecting or disconnecting Cursor and sessions. The power button quits the app.
- **Touch Bar layer**: open a layer, or turn it off. Only on Macs with a Touch Bar. An open layer hides while the panel is open and comes back when you close it.

## The Touch Bar layers

A small **AI** button (an A with a bar) sits in the Control Strip next to brightness and volume:

![The stock Touch Bar with the AI button in the Control Strip](docs/screens/normal.png)

Tap it to open the AI layer, and again to go round AI → Sessions → Status → Apps → AI. The **x** returns to the stock Touch Bar. The app always starts with the stock Touch Bar.

### AI

With one tool, its limits show straight away:

![AI layer with one tool](docs/screens/ai.png)

With two or more, you see their logos. Tap a logo to open its limits, tap it again to close them:

![AI layer with three tools: only the logos](docs/screens/ai-tools.png)

![Cursor tapped: its monthly usage opens next to the logo](docs/screens/ai-cursor.png)

Tap the limits to open the app, or long‑press them to refresh.

### Sessions

**Off until you turn it on:** click **Connect** under Sessions in the menu bar panel. It adds hooks to the settings of the tools you use, and only then does this layer appear. **Disconnect sessions** under Settings removes them again.

One pill for every Claude Code, Codex, Antigravity or Cursor session open in a terminal, with the name of its project folder. The ones that wait for you come first:

![Sessions layer: web-shop waits, api-server and mobile-app work, blog is ready](docs/screens/sessions.png)

| Pill | State | Meaning |
|---|---|---|
| red | Waiting | it asks for a permission or has a question |
| orange | Working | it is busy with your last message |
| green | Ready | it has finished, or you have not asked anything yet |

The menu bar panel shows the state in words. If the colors are hard to tell apart, turn on **Show state icons** under Settings (the gear) in that panel: each pill then also has an exclamation mark, arrows or a check mark. The icons are on from the start if **Differentiate without color** is on in macOS (System Settings → Accessibility → Display).

Tap a pill to go to its session. In Apple's Terminal that is the exact tab; macOS asks once whether TouchBar Layers may control Terminal. Other terminal apps only come to the front.

#### Answer without leaving your work

When Claude Code or Codex asks for a permission, its pill turns red. Tap it to see the command and answer on the Touch Bar:

![The command npm install stripe with Deny, Allow and Always buttons](docs/screens/sessions-allow.png)

- **Deny** refuses it. Claude Code then stops and waits for you, as with No in the terminal.
- **Allow** allows it once.
- **Always…** (Claude Code) first shows what would be allowed from now on, such as `npm view *`, then **Always allow** confirms it. The rule is the one Claude Code suggests and is saved in its own settings. It can be narrower than the choice in the terminal: for `python3 -c …` the terminal offers `python3 *`, the Touch Bar only that exact command. When Claude Code suggests no rule, **Open Terminal** is there instead.
- **Open Terminal** leaves the question to the terminal.

![After Always: npm install * with an Always allow button](docs/screens/sessions-always.png)

Swipe the command to read all of it. When it is very long, has several lines or contains invisible characters, there is no Allow: check it in the terminal. For file edits you see the file name, not the change. Hold a red pill to go straight to its terminal. You can always answer in the terminal instead.

#### What works with which tool

| | Claude Code | Codex | Antigravity | Cursor |
|---|---|---|---|---|
| Working and Ready | yes | yes | yes | yes |
| Waiting (red) | yes | yes | **no** | **no** |
| Allow and Deny on the Touch Bar | yes | yes | **no** | **no** |
| Always allow on the Touch Bar | yes | **no** | **no** | **no** |
| Go to its Terminal tab | yes | yes | yes | yes |

The gaps come from what each tool tells other apps:

- **Antigravity and Cursor** do not report that they wait for a permission. A session that waits for you looks the same as one that works: orange. Tap it to check. After you cancel one of their permission prompts, it can stay orange until your next message.
- **Codex** does not accept "always" from other apps, so choose that in the terminal. It also shows no question of its own while the Touch Bar has it: after 10 seconds without a tap, or at once when the Sessions layer is not open, the question appears in the terminal as usual. And it runs new hooks only after you trust them: type `/hooks` in Codex once, and again after an update that changes them.
- **Claude Code** asks in the terminal and on the Touch Bar at the same time. If you allow a command in the terminal, the pill stays red until that command has finished. Its multiple-choice questions and plans are answered in the terminal.
- **Only sessions in a terminal** are shown, not those in desktop apps, Cursor's app included. Sessions that were open before you connected appear with their next message; some tools need a restart first.

### Status

Crypto and currency rates of your choice (BTC and EUR/USD by default), VPN state, free disk space, temperature and weather. The battery appears when you unplug:

![Status layer](docs/screens/status.png)

![Status layer on battery](docs/screens/status-battery.png)

### Apps

Large app icons, tap to launch:

![Apps layer](docs/screens/apps.png)

### The AI tile, decoded

```
 [logo]  5h  83% ━━━━━━━░░  3h 20m     7d  80% ━━━━━━━░░  2d 14h
          │    │    │          └ time until this window resets
          │    │    └ remaining share of the window
          │    └ percent left (never "used")
          └ window length, taken from the provider
```

| Colour | Remaining |
|---|---|
| 🟢 green | > 60 % |
| 🟡 yellow | 30–60 % |
| 🟠 orange | 10–30 % |
| 🔴 red | < 10 % |
| ⚪ grey + `~` | data is stale; the last known value is kept |

If there has never been any data the tile says `N/A`. It never pretends you have 100 %.

## Requirements

- A Mac with macOS 15 or later, Apple Silicon or Intel. The layers need a MacBook Pro with a Touch Bar; without one you get the menu bar panel. The panel-only mode has been tested by switching the Touch Bar off in the app, not yet on a Mac that has none. The installer detects the chip and builds for it (`TBL_ARCH=arm64|x86_64|universal` overrides); release downloads are universal.
- Command Line Tools for Xcode (`xcode-select --install`): they provide `/usr/bin/python3`, and `swiftc` when you build from source.
- Node.js 18+ (from nodejs.org, Homebrew, or anywhere on your `PATH`; or set `TBL_NODE=/path/to/node`).
- For Codex limits: the ChatGPT desktop app or the `codex` CLI, signed in.
- For Claude limits: the Claude desktop app (it ships Claude Code) and a one‑time sign‑in to Claude Code in Terminal.

## Install

**From source:**

```bash
git clone https://github.com/saadtahir-dev/touchbar-ai-limits.git
cd touchbar-ai-limits
./scripts/install.sh
```

**From the latest release** (prebuilt app, no Swift build):

```bash
cd ~/Downloads
curl -fLO https://github.com/saadtahir-dev/touchbar-ai-limits/releases/latest/download/touchbar-layers.zip
unzip -oq touchbar-layers.zip && cd touchbar-layers && ./scripts/install.sh
```

The prebuilt app is ad‑hoc signed but not notarized by Apple. Downloading with `curl` as above works as is; if you download the zip in a browser instead, macOS may refuse to start the app, so use the commands above or build from source.

Then, once:

1. **Find the AI icon** in the menu bar and, with a Touch Bar, the AI button in the Control Strip. If the button is missing, check System Settings → Keyboard → Touch Bar Settings → **Show Control Strip**.
2. **Sign in to Claude Code once** (only for Claude limits): run `~/.local/bin/claude` in Terminal, with a Claude Pro or Max subscription. Claude's limits show `N/A` until you have signed in.
3. **Connect Cursor** (optional): click **Connect Cursor** in the menu bar panel (or Settings › Connect Cursor…) and approve the sign‑in in your browser. Cursor's command-line tool is installed if you don't have it.

   <img src="docs/screens/connect-cursor.png" width="460" alt="The Connect Cursor window with its three steps">
4. **Local weather** (optional). Set `"location": {"auto": true}` in `settings.json`, restart the app and allow location when macOS asks. Coordinates are rounded to 0.1° (about 11 km), saved locally, and sent in that rounded form to Open‑Meteo to fetch the forecast. Otherwise the coordinates of the city set in `settings.json` are sent. To send nothing at all, remove the temperature and weather tiles from the Status layer.

Running `install.sh` again updates everything in place. It keeps a `profiles.json` you have edited, and your `settings.json`. Use `./scripts/install.sh --reset-profiles` to go back to the default layout.

## Uninstall

```bash
./scripts/uninstall.sh --dry-run   # show what would be removed
./scripts/uninstall.sh             # remove everything
```

Rollback removes the background agents, the app, its settings, cache and logs, the Claude Code status line hook, the session hooks and the `claude` shim. It does not touch Cursor's command-line tool, Node.js, your Claude Code sign‑in, or the location permission (System Settings → Privacy & Security → Location Services).

## How it works

```
   Control Strip "AI" button, menu bar panel, x on the panel
     normal → [ 🤖 AI → 💬 Sessions → 📊 Status → 📅 Apps → 🤖 AI … ] → x → normal  (drawn by TouchBarLayers.app)

   ai-quota.mjs (Node, every 1–5 min) ──► ~/Library/Caches/touchbar-layers/*.json ──► TouchBarLayers.app (Swift)
     • Codex: codex app-server                    ▲                                  draws the layer with the
     • Cursor: cursor-agent /usage (20 min)       │                                  private Touch Bar API
     • BTC / FX / weather                         │
     • Claude: claude -p /usage                  │
   Claude Code (while you use it) ────────────────┘ status line → rate_limits only, between the checks
```

- **Menu bar panel.** Reads the same cached numbers as the layers. Its refresh button restarts the collector, which checks everything at once.
- **Layers.** The app adds one **AI** button to the Control Strip and changes no macOS Touch Bar or Fn setting. A tap on it opens the next layer, which is drawn over the bar next to the Control Strip. The x on the panel closes it, and the menu bar panel can open a layer directly.
- **Upgrading from an older version.** Older versions changed the Touch Bar settings and added Fn buttons (Quick Actions). On the first `install.sh` run the installer undoes that once: it restores your saved Touch Bar settings and removes only those Quick Actions (recognised by their content, other Quick Actions stay). It then prints a hint to run `sudo pkill TouchBarServer`, which is needed for the restored settings to take effect; the script never runs `sudo` itself.
- **Codex.** `ai-quota.mjs` talks to the local `codex app-server` over JSON‑RPC (`account/rateLimits/read`). The account id in the response is discarded.
- **Claude.** Every 5 minutes, or every minute while Claude Code or the Claude app is open, `ai-quota.mjs` runs `claude -p /usage`, which reports the whole account, including claude.ai and your other devices, and uses no tokens. It starts Claude Code without a window and exits; if its text cannot be read, the last known numbers stay. Between these checks, Claude Code passes `rate_limits` (5‑hour and 7‑day, percent used and reset time) to its status line command. The status line script saves **only** those numbers, so they update at once while you use Claude Code. TouchBar Layers reads and stores no sign-in tokens.
- **Cursor.** Only after **Connect Cursor…**: every 20 minutes `cursor-usage.py` starts Cursor's own command-line tool in an empty folder, opens its `/usage` screen and reads the percentage and the reset date. It sends no prompt and reads no token, and the tool is blocked from Documents, Desktop, Downloads, iCloud Drive and your AI skills meanwhile; the tool keeps its own sign‑in. **Disconnect Cursor** stops it. If a new version of the tool changes that screen, the limits turn grey instead of showing wrong numbers.
- **Sessions.** Only after **Connect**: the app adds hooks to `~/.claude/settings.json`, `~/.codex/hooks.json`, `~/.gemini/config/hooks.json` and `~/.cursor/hooks.json`, for the tools you use, next to any hooks you already have. When a session starts, gets a message, asks for a permission, finishes a tool or ends, the tool runs `session-hook.mjs`, which writes the session's folder, state and terminal to `~/Library/Caches/touchbar-layers/sessions`. When Claude Code or Codex asks for a permission, the hook also passes the question to the app over a local socket that only your user can open, and returns your tap. Without a tap it decides nothing, and the tool asks in the terminal as usual.
- **Status data.** Crypto prices from Coinbase, exchange rates from open.er-api.com, weather from Open‑Meteo. All free, no API keys. Only the pairs that appear as tiles in your layout are requested.
- **No flicker.** Tiles update in place; during a refresh the previous values stay until new ones arrive.

### Customize your layers

Your own copies live in `~/Library/Application Support/touchbar-layers/`. Updates never overwrite a file you have changed; an unchanged `profiles.json` follows the new default (`install.sh --reset-profiles` restores the defaults). After editing, close the layer and open it again from normal to apply; new market tiles get their first value within five minutes.

**`profiles.json`** lists the layers and the tiles on each. Tile types: `tools` (the whole AI layer), `sessions` (the whole Sessions layer), `quota`, `appIcon`, `value`, `clock`, `vpn`, `disk`, `battery`, `weatherIcon`, `flexibleSpace`, `text`. Every tile can have `onTap` and `onLongPress` actions (`launchApp`, `openURL`, `refreshQuota`, `switchProfile`).

Rates and prices are `value` tiles. Put any pair in `source`:

```json
{ "type": "value", "label": "ETH",     "source": "crypto:ETH",  "format": "usd"  },
{ "type": "value", "label": "EUR/USD", "source": "fx:EUR/USD",  "format": "rate" },
{ "type": "value", "label": "USD/JPY", "source": "fx:USD/JPY",  "format": "rate" }
```

- `crypto:<SYMBOL>` is the USD price of any coin Coinbase lists, `fx:<BASE>/<QUOTE>` any pair of ISO currency codes.
- `format`: `usd` shows `$48.5K`, `rate` shows `1.09`, `temp` shows `30°C` or `86°F`, following your region settings. The clock follows the system 12/24-hour format.
- Add apps to the Apps layer with `{ "type": "appIcon", "app": "/Applications/Slack.app", "width": 40, "onTap": { "action": "launchApp", "app": "/Applications/Slack.app" } }`. Apps that are not installed are skipped.
- `flexibleSpace` pushes the tiles around it apart, which is how the Status layer gets its left, centre and right groups.

**Language.** The app and its install scripts follow your system language (25 languages, English otherwise). To use another one, pick it under Settings › **Language** in the menu bar panel.

**`settings.json`** controls weather: `"location": {"auto": true}` to follow your Mac's location, or `"auto": false` with a fixed `"weather": {"name": "Berlin", "lat": 52.52, "lon": 13.41}`.

## Privacy and costs, honestly

- **Keychain is never touched.** Earlier designs read the Claude OAuth token; this project deliberately does not.
- **No prompts are sent to Claude.** The limits come from Claude Code's own `/usage` command and status line, so showing them uses none of your quota.
- **Only official endpoints and local CLIs** for Codex, Claude and Cursor.
- **Weather needs a location.** With automatic location on (off by default), your coordinates rounded to 0.1° are sent to Open‑Meteo; with it off, the coordinates of the city in `settings.json` are sent. Remove the weather tiles to send none. Market data requests (Coinbase, open.er-api.com) contain no personal data.
- **An existing Claude Code status line is left alone.** The installer does not replace it. Claude's limits then come only from `/usage`.
- Caches are written with mode `0600` and contain only percentages, reset times, public prices and, for open sessions, the project folder, state and terminal. Your prompts, commands and the answers are never saved: a command shown on the Touch Bar stays in memory until it is answered.

## Caveats

- **Private API.** The Touch Bar layers use Apple's private `DFRFoundation` framework (the same approach as MTMR and Pock). It may break in a future macOS release; the menu bar panel does not depend on it. No SIP changes, no code injection.
- **Ad‑hoc signing.** The app is built locally and signed ad hoc. After a rebuild macOS may ask again for the location permission and for the permission to control Terminal.
- Code comments are partly in Russian. The interface translations have not been reviewed by native speakers; corrections are welcome in `app/Resources/<language>.lproj`.

## Development

```bash
node --test test/*.test.mjs   # unit tests for the data layer (Node 18+)
./scripts/build-app.sh                       # build the Swift app into build/
node ai-quota.mjs --once   # one collection pass, prints a summary
```

Project layout:

```
app/Sources/        Swift app: menu bar panel, private Touch Bar wrapper, layers, tiles
ai-quota.mjs        collector daemon (Codex, Claude, market data, weather)
lib/                pure functions, covered by tests
scripts/            install, uninstall, restore of old Touch Bar settings, Claude Code status line, session hooks
config/             default profiles and settings
```

## Credits

This project started as a fork of [TouchBar Layers](https://github.com/Genesius001/touchbar-layers) by [Genesius001](https://github.com/Genesius001), who created the app, its layers and the first limits display. If you like it, please star the original too.

<img src="docs/screens/touchbar-photo-wide.jpg" width="600" alt="The original TouchBar Layers on a MacBook Pro">

_The original TouchBar Layers. Photo by Genesius001._

The original stays focused on Codex and Claude on the Touch Bar. This edition goes its own way with the menu bar panel, Cursor, Macs without a Touch Bar and 25 languages. [Saad Tahir](https://github.com/saadtahir-dev) maintains it; please report its problems [here](https://github.com/saadtahir-dev/touchbar-ai-limits/issues), not to the original project.

On your Mac the app is still called **TouchBar Layers** and uses the same files as the original, so installing one replaces the other. To switch back, install the original with `./scripts/install.sh --reset-profiles`, because it does not know this edition's AI layer.

## Contributing

Issues and pull requests are welcome, especially new tile types, other AI providers, English translations of comments, and testing on other Touch Bar Macs.

## License

[MIT](LICENSE)

*Not affiliated with Apple, OpenAI, Anthropic or Anysphere. ChatGPT, Codex, Claude, Cursor, Touch Bar and their logos are trademarks of their respective owners.*
