The first release of TouchBar AI Limits, an extended edition of [TouchBar Layers](https://github.com/Genesius001/touchbar-layers) by [Genesius001](https://github.com/Genesius001).

**New compared with TouchBar Layers 0.1.0**
- The stock Touch Bar stays. A small TBL button in the Control Strip opens the AI, Status and Apps layers, and the x returns to normal. No macOS Touch Bar or Fn setting is changed.
- Claude's limits cover the whole account, including claude.ai and your other devices. They are checked every minute and use none of your quota.
- Cursor plan usage, opt-in: choose Connect Cursor… in the menu bar item.
- The AI layer shows the tools you have: one with its limits, or several as logos that open on tap.
- 25 languages. The temperature and the clock follow your region settings.
- Automatic location is off by default.

**Install** (Terminal):

```bash
cd ~/Downloads
curl -fLO https://github.com/saadtahir-dev/touchbar-ai-limits/releases/latest/download/touchbar-layers.zip
unzip -oq touchbar-layers.zip && cd touchbar-layers && ./scripts/install.sh
```

The zip contains the source and a prebuilt `TouchBarLayers.app` for Apple Silicon and macOS 15 or later, so no Swift build is needed. The app is ad‑hoc signed, not notarized. See the README for requirements, the one‑time setup steps and uninstall.

**Upgrading from TouchBar Layers:** this edition replaces it and keeps your settings. The installer undoes the old Touch Bar and Fn changes once; run `sudo pkill TouchBarServer` afterwards for the restored settings to apply.

**Known gaps**
- Tested on macOS 27.3 only, not on macOS 15.
- Codex limits were tested with a stand-in, not a real account.
- The translations have not been reviewed by native speakers.
