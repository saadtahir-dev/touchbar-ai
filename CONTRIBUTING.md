# Contributing

Thanks for helping! Issues and pull requests are welcome, especially new tile types, other AI providers and testing on other Touch Bar Macs.

This is an extended edition of [TouchBar Layers](https://github.com/Genesius001/touchbar-layers). Changes that fit the original are welcome there too.

## Before you open a pull request

- Keep one change per pull request. Small, focused PRs get reviewed and merged much faster.
- Run the tests and the build locally:
  ```bash
  node --test test/*.test.mjs
  for f in scripts/*.sh; do bash -n "$f"; done
  ./scripts/build-app.sh
  ```
- New logic goes in `lib/` as pure functions with tests in `test/`.
- New features that change what users see by default should be opt-in.
- Do not read the Keychain or touch tokens: the project only reads local usage data.

CI runs on every pull request. For first-time contributors a maintainer has to approve the run, so it can take a little while.

## Reporting bugs

Use the bug report form and include your Mac model, Intel or Apple Silicon, and macOS version. Questions and ideas are welcome as issues too. Security problems: see [SECURITY.md](SECURITY.md).
