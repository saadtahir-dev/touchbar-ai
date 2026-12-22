See which of your AI sessions waits for you, and answer it from the Touch Bar.

**New since 0.3.0**
- **Sessions.** Every Claude Code, Codex, Antigravity and Cursor session open in a terminal, in the menu bar panel and on a new Touch Bar layer: red waits for you, orange works, green is ready. Tap one to go to its Terminal tab.
- **Allow and Deny on the Touch Bar** for Claude Code and Codex, with the command shown first. For Claude Code also **Always allow**, which shows the rule before you confirm it.
- **Off until you turn it on.** Click **Connect** under Sessions in the menu bar panel. It adds hooks to the settings of the tools you use, next to your own, and **Disconnect sessions** removes them. Prompts and commands are never saved.
- **Show state icons** in Settings, for people who cannot tell the colors apart. On from the start if macOS is set to differentiate without color.
- Fixed: a Touch Bar layer opened from the menu bar panel had no x to close it.
- The layer buttons in the panel are as wide as their words.

**Good to know**
- Antigravity and Cursor do not report that they wait for a permission, so they never turn red and cannot be answered from the Touch Bar.
- In Codex, type `/hooks` once after connecting and trust the new hooks.
- Going to the exact tab works in Apple's Terminal; other terminal apps only come to the front.
- The README has a table of what works with which tool.

**Install** (Terminal):

```bash
cd ~/Downloads
curl -fLO https://github.com/saadtahir-dev/touchbar-ai-limits/releases/latest/download/touchbar-layers.zip
unzip -oq touchbar-layers.zip && cd touchbar-layers && ./scripts/install.sh
```

The zip contains the source and a prebuilt `TouchBarLayers.app` for Apple Silicon and Intel, macOS 15 or later, so no Swift build is needed. The app is ad‑hoc signed, not notarized. See the README for requirements, the one‑time setup steps and uninstall.

**Upgrading:** run the same commands. Your settings and an edited `profiles.json` are kept. This edition replaces the original [TouchBar Layers](https://github.com/Genesius001/touchbar-layers) by [Genesius001](https://github.com/Genesius001) if you have it.

**Known gaps**
- This version was tested on one Apple Silicon MacBook Pro with a Touch Bar and macOS 27.3, not on macOS 15, on Intel or on a Mac without a Touch Bar.
- Codex limits were tested with a stand-in, not a real account. Codex sessions were tested with a real one.
- The translations have not been reviewed by native speakers.
