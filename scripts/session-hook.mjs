#!/usr/bin/env node
// Hook for Claude Code, Codex, Antigravity and Cursor: node session-hook.mjs <claude|codex|antigravity|cursor>, the event comes as JSON on stdin.
// Writes one small file per session: tool, folder, state, terminal. No prompts, answers, commands or tokens.
// It never decides anything for the tool: whatever happens here, the tool goes on as if there were no hook.
import { promises as fs } from 'node:fs';
import { execFileSync } from 'node:child_process';
import { setTimeout as sleep } from 'node:timers/promises';
import os from 'node:os';
import path from 'node:path';
import { parseEvent, nextSession, locate } from '../lib/sessions-core.mjs';

const DIR = process.env.TBL_SESSIONS_DIR || path.join(os.homedir(), 'Library/Caches/touchbar-layers/sessions');

// Tools running side by side fire hooks at the same moment, and each one reads, changes and writes the same file.
async function locked(file, work) {
  const lock = `${file}.lock`;
  for (let i = 0; i < 40; i++) {
    try { await fs.mkdir(lock); break; } catch (e) { if (e.code !== 'EEXIST') throw e; }
    await sleep(25); // after a second the owner has crashed: go on without it
  }
  try { await work(); } finally { await fs.rmdir(lock).catch(() => {}); }
}

async function main() {
  if (process.env.TBL_PROBE) return; // our own Cursor usage check, see cursor-usage.py
  let raw = '';
  for await (const chunk of process.stdin) raw += chunk;
  const event = parseEvent(process.argv[2], JSON.parse(raw));
  if (!event) return;
  const where = locate(execFileSync('/bin/ps', ['-Ao', 'pid=,ppid=,tty=,comm='], { encoding: 'utf8', maxBuffer: 1 << 24 }), process.ppid, event.tool);
  if (!where && event.kind !== 'end') return;
  await fs.mkdir(DIR, { recursive: true, mode: 0o700 });
  const file = path.join(DIR, `${event.tool}-${event.id}.json`);
  await locked(file, async () => {
    const prev = await fs.readFile(file, 'utf8').then(JSON.parse).catch(() => null);
    const next = nextSession(prev, event, where, new Date().toISOString());
    if (!next) { await fs.rm(file, { force: true }); return; }
    const tmp = `${file}.${process.pid}.tmp`;
    await fs.writeFile(tmp, JSON.stringify(next), { mode: 0o600 });
    await fs.rename(tmp, file);
  });
}

try { await main(); } catch {}
if (['antigravity', 'cursor'].includes(process.argv[2])) process.stdout.write('{}'); // they expect JSON; {} means "no opinion"
