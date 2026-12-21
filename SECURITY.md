# Security policy

TouchBar Layers runs on your Mac with your user rights: it installs LaunchAgents, a Claude Code status line hook, session hooks for Claude Code, Codex, Antigravity and Cursor, and a `claude` shim, and reads local usage files. A tap on the Touch Bar can approve a command of Claude Code or Codex; the question and the answer travel over a Unix socket in `~/Library/Caches/touchbar-layers/sessions` that only your user can open. We take reports about any of these seriously.

## Supported versions

Only the latest version gets security fixes.

## Reporting a vulnerability

Please do **not** open a public issue for a security problem.

Report it privately through GitHub: open the **Security** tab of this repository and click **Report a vulnerability**. Include the steps to reproduce, the macOS version and Mac model, and what an attacker could achieve.

Once a fix is released we will credit you in the release notes, unless you prefer to stay anonymous.
