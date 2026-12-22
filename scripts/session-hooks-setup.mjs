#!/usr/bin/env node
// Adds or removes our session hooks in the settings of Claude Code, Codex, Antigravity and Cursor.
//   node session-hooks-setup.mjs add [node]   only for tools that are already used on this Mac; [node] runs the hooks:
//                                             process.execPath would be a Homebrew version folder, gone after an upgrade
//   node session-hooks-setup.mjs refresh [node]   add, but only when the user has connected sessions; for updates
//   node session-hooks-setup.mjs remove
// The user connects sessions in the menu bar panel; the marker file tells the app and the installer.
// Prints the names of the tools it changed. Exit code 1: a settings file could not be read or written, it was left as it was.
import { promises as fs } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { addHooks, removeHooks } from '../lib/sessions-core.mjs';

const home = os.homedir();
const codex = process.env.CODEX_HOME || path.join(home, '.codex');
const TOOLS = [
  { id: 'claude', name: 'Claude Code', dir: path.join(home, '.claude'), file: path.join(home, '.claude/settings.json') },
  { id: 'codex', name: 'Codex', dir: codex, file: path.join(codex, 'hooks.json') },
  { id: 'antigravity', name: 'Antigravity', dir: path.join(home, '.gemini/config'), file: path.join(home, '.gemini/config/hooks.json') },
  { id: 'cursor', name: 'Cursor', dir: path.join(home, '.cursor'), file: path.join(home, '.cursor/hooks.json') },
];
const command = `"${process.argv[3] || process.execPath}" "${path.join(path.dirname(fileURLToPath(import.meta.url)), 'session-hook.mjs')}"`;

const marker = path.join(home, 'Library/Application Support/touchbar-layers/sessions-connected');
let mode = process.argv[2];
if (!['add', 'refresh', 'remove'].includes(mode)) { console.error('usage: session-hooks-setup.mjs add|refresh [node] | remove'); process.exit(2); }
if (mode === 'refresh') {
  if (!(await fs.stat(marker).catch(() => null))) process.exit(0);
  mode = 'add';
}

const changed = [];
for (const t of TOOLS) {
  try {
    if (!(await fs.stat(t.dir).catch(() => null))) continue;
    const file = await fs.realpath(t.file).catch(() => t.file); // a settings file may be a symlink into a dotfiles folder
    const text = await fs.readFile(file, 'utf8').catch((e) => { if (e.code === 'ENOENT') return null; throw e; });
    if (text === null && mode === 'remove') continue;
    const before = text?.trim() ? JSON.parse(text) : {};
    const after = mode === 'add' ? addHooks(t.id, before, command) : removeHooks(t.id, before);
    if (JSON.stringify(before) === JSON.stringify(after)) continue;
    if (t.id !== 'claude' && !Object.keys(after).length) {
      await fs.rm(file); // the file held nothing but our hooks
    } else {
      const old = text === null ? null : await fs.stat(file);
      if (text !== null && mode === 'add') await fs.copyFile(file, `${file}.tbl-hooks-backup`, fs.constants.COPYFILE_EXCL).catch((e) => { if (e.code !== 'EEXIST') throw e; });
      const tmp = `${file}.${process.pid}.tmp`;
      await fs.writeFile(tmp, `${JSON.stringify(after, null, 2)}\n`, { mode: old ? old.mode & 0o777 : 0o600 });
      await fs.rename(tmp, file);
    }
    if (mode === 'remove') await fs.rm(`${file}.tbl-hooks-backup`, { force: true });
    changed.push(t.name);
  } catch (e) {
    console.error(`${t.file}: ${e.message}`);
    process.exitCode = 1;
  }
}
if (mode === 'add') {
  await fs.mkdir(path.dirname(marker), { recursive: true });
  await fs.writeFile(marker, '');
} else {
  await fs.rm(marker, { force: true });
}
if (changed.length) console.log(changed.join(', '));
