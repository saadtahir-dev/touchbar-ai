The app is the same as in 0.4.0. This release changes only how releases are made.

**New since 0.4.0**
- Releases are now built and published on a Mac with `scripts/release.sh`, so they no longer wait for GitHub's Mac build machines. Before it builds, the script checks that the tag is pushed, that the version matches and that these notes are new.

For what 0.4.0 added (Sessions on the Touch Bar, Allow and Deny), see the [0.4.0 release](https://github.com/saadtahir-dev/touchbar-ai-limits/releases/tag/v0.4.0).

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
