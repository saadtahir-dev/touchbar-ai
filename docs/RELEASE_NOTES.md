Your Claude, Codex and Cursor limits now open from the menu bar, on any Mac.

**New since 0.2.0**
- A limits panel in the menu bar: every limit with its bar and reset time, a refresh button, the language, Connect Cursor and the Touch Bar layer switch.
- Macs without a Touch Bar are supported: the panel is the whole app there.
- Claude's limits are checked every minute while Claude Code or the Claude app is open, and every 5 minutes otherwise. Checking uses none of your quota.
- The Control Strip button shows the app's AI icon instead of "TBL".
- The Codex logo shows even when you only have the command-line tool.
- Status layer: the clock is gone, so the AI button stays at the end on battery. You can add the `clock` tile back in `profiles.json`.
- The panel is translated into all 25 languages.

**Install** (Terminal):

```bash
cd ~/Downloads
curl -fLO https://github.com/saadtahir-dev/touchbar-ai-limits/releases/latest/download/touchbar-layers.zip
unzip -oq touchbar-layers.zip && cd touchbar-layers && ./scripts/install.sh
```

The zip contains the source and a prebuilt `TouchBarLayers.app` for Apple Silicon and Intel, macOS 15 or later, so no Swift build is needed. The app is ad‑hoc signed, not notarized. See the README for requirements, the one‑time setup steps and uninstall.

**Upgrading:** run the same commands. Your settings and an edited `profiles.json` are kept. This edition replaces the original [TouchBar Layers](https://github.com/Genesius001/touchbar-layers) by [Genesius001](https://github.com/Genesius001) if you have it.

**Known gaps**
- This version was tested on one Apple Silicon Mac with macOS 27.3, not on macOS 15 or on Intel.
- The panel-only mode was tested by switching the Touch Bar off in the app, not on a Mac that has none.
- Codex limits were tested with a stand-in, not a real account.
- The translations have not been reviewed by native speakers.
