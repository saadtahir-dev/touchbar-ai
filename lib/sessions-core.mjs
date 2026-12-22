// AI sessions: turns hook events of Claude Code, Codex, Antigravity and Cursor into one state per session.
// Pure functions only; scripts/session-hook.mjs and scripts/session-hooks-setup.mjs do the reading and writing.
import { createHash } from 'node:crypto';

// Which hook events each tool sends us and what they mean.
// Antigravity and Cursor have no event for "waiting for permission", so their sessions are only working or ready.
export const EVENTS = {
  claude: {
    SessionStart: 'start', UserPromptSubmit: 'work', PermissionRequest: 'ask', PostToolUse: 'answered', PostToolUseFailure: 'answered',
    Stop: 'ready', StopFailure: 'ready', Interrupt: 'ready', SessionEnd: 'end',
  },
  codex: {
    SessionStart: 'start', UserPromptSubmit: 'work', PermissionRequest: 'ask', PostToolUse: 'answered',
    Stop: 'ready', Interrupt: 'ready', SessionEnd: 'end',
  },
  antigravity: { SessionStart: 'start', PreInvocation: 'work', Stop: 'ready' },
  cursor: { sessionStart: 'start', beforeSubmitPrompt: 'work', stop: 'ready', sessionEnd: 'end' },
};

// Names one tool call, so that only its own result ends the wait and not another call finishing next to it.
// A hash, because commands can hold secrets. Only fields that stay the same after the user answers.
function callKey(input) {
  const i = input.tool_input ?? {};
  const what = i.command ?? i.file_path ?? i.url ?? i.questions?.[0]?.question ?? '';
  return createHash('sha256').update(JSON.stringify([input.agent_id ?? '', input.tool_name ?? '', what])).digest('hex').slice(0, 16);
}

/** Common shape of a hook event, or null when it is not ours to track (unknown event, no id, a subagent's own session). */
export function parseEvent(tool, input) {
  const kind = EVENTS[tool]?.[input?.hook_event_name ?? input?.hookEventName];
  const id = input?.session_id ?? input?.conversationId;
  if (!kind || typeof id !== 'string' || !/^[\w-]{1,128}$/.test(id)) return null; // the id becomes a file name
  if (input.rootConversationId && input.rootConversationId !== id) return null;
  return { tool, id, kind, cwd: input.cwd || (input.workspacePaths ?? input.workspace_roots)?.[0] || '', call: callKey(input), prompt: input.prompt_id ?? input.turn_id };
}

/**
 * Next stored state; null removes the session. `prev` is the stored state or null, `where` is { pid, tty, app }.
 * `now` is when the hook started. Hooks run in the background, so on a busy Mac an earlier event can arrive after a later one.
 */
export function nextSession(prev, event, where, now) {
  if (event.kind === 'end') return null;
  if (!prev && ['ready', 'answered'].includes(event.kind)) return null; // a late one, the session has ended: do not bring it back
  if (prev && now < (prev.turn ?? '')) return prev; // belongs to a turn that is over
  if (event.kind === 'work' && event.prompt && prev?.prompt === event.prompt) return prev; // this turn has already moved on
  const late = prev && now < prev.at;
  let waiting = prev?.waiting ?? [];
  let state = prev?.state ?? 'ready';
  switch (event.kind) {
    case 'start': break; // also sent in the middle of a turn, after compacting
    case 'work': if (!late) waiting = []; state = 'working'; break;
    case 'ask': waiting = [...waiting.filter((k) => k !== event.call), event.call]; break;
    case 'answered':
      waiting = waiting.filter((k) => k !== event.call);
      if (state === 'waiting') state = 'working';
      break;
    case 'ready': waiting = []; state = 'ready'; break;
  }
  if (waiting.length) state = 'waiting';
  return { tool: event.tool, id: event.id, cwd: prev?.cwd || event.cwd, /* the project it was started in, wherever it goes */ ...where, state, waiting, since: prev?.state === state ? prev.since : now, turn: ['work', 'ready'].includes(event.kind) ? now : prev?.turn, prompt: event.kind === 'answered' ? prev?.prompt : event.prompt ?? prev?.prompt, at: late ? prev.at : now };
}

// Process names, where they differ from the tool's name: the official Antigravity installer calls it agy, and Cursor's command is agent or cursor-agent.
const PROCESS = { antigravity: ['antigravity', 'agy'], cursor: ['cursor-agent', 'agent'] };

/**
 * Where a session runs, from the process list (`ps -Ao pid=,ppid=,tty=,comm=`): the tool's own process, its terminal and the app around it.
 * null when it has no terminal: a desktop app, our own `claude -p /usage`, or a run started by another session.
 */
export function locate(ps, pid, tool) {
  const table = new Map();
  for (const line of ps.split('\n')) {
    const m = line.match(/^\s*(\d+)\s+(\d+)\s+(\S+)\s+(.+?)\s*$/);
    if (m) table.set(Number(m[1]), { pid: Number(m[1]), ppid: Number(m[2]), tty: m[3], comm: m[4] });
  }
  const chain = [];
  for (let p = table.get(pid); p && p.pid > 1 && !chain.includes(p); p = table.get(p.ppid)) chain.push(p);
  const own = chain.find((p) => (PROCESS[tool] ?? [tool]).includes(p.comm.split('/').pop()));
  if (!own || own.tty.startsWith('?')) return null;
  const app = chain.map((p) => p.comm.match(/^(.*?\.app)\/Contents\/MacOS\//)?.[1]).filter(Boolean).pop() ?? null;
  return { pid: own.pid, tty: own.tty, app };
}

// ---- Permission questions answered on the Touch Bar (Claude Code and Codex) ----

// How long the hook waits for a tap. Claude Code shows its own question meanwhile; Codex shows nothing until the hook
// ends, so the app hangs up on Codex much earlier unless the question is open on the Touch Bar.
export const ASK_SECONDS = { claude: 590, codex: 60 };

const DENIED = 'The user denied this from the Touch Bar.';

// Line breaks and invisible characters could hide a part of the text on the Touch Bar.
const isShowable = (text) => text.length > 0 && text.length <= 200 && !/[\p{C}\p{Zl}\p{Zp}]/u.test(text);

// What Claude Code's own "always allow" choice would allow, in words; null when we cannot say it, then it is not offered.
function alwaysText(s) {
  if (s?.type === 'setMode' && s.mode === 'acceptEdits') return { kind: 'edits' };
  if (s?.type !== 'addRules' || s.behavior !== 'allow' || s.rules?.length !== 1) return null;
  const { toolName, ruleContent } = s.rules[0];
  const text = ruleContent || toolName;
  return typeof text === 'string' && isShowable(text) ? { kind: 'rule', text } : null;
}

/** The question for the app, or null when it has to be answered in the terminal. `safe`: all of it is shown, so Allow can be offered. */
export function askFor(event, input) {
  if (event.kind !== 'ask' || ['AskUserQuestion', 'ExitPlanMode'].includes(input.tool_name)) return null;
  const i = input.tool_input ?? {};
  const short = (p) => (event.cwd && p.startsWith(`${event.cwd}/`) ? p.slice(event.cwd.length + 1) : p);
  let text;
  if (input.tool_name === 'apply_patch') {
    const files = [...String(i.command ?? '').matchAll(/^\*\*\* (?:Add|Update|Delete) File: (.+)$/gm)].map((m) => short(m[1]));
    text = files.length ? `Edit ${files.join(', ')}` : String(i.command ?? '');
  } else if (typeof i.command === 'string') text = i.command;
  else if (typeof i.file_path === 'string') text = `${input.tool_name} ${short(i.file_path)}`;
  else text = `${input.tool_name} ${JSON.stringify(i)}`;
  const safe = isShowable(text);
  return {
    session: event.id, tool: event.tool, call: event.call, safe,
    text: text.slice(0, 200).replace(/[\p{C}\p{Zl}\p{Zp}]+/gu, ' ⏎ '),
    always: safe && event.tool === 'claude' ? alwaysText(input.permission_suggestions?.[0]) : null,
  };
}

/** Hook output for a choice made on the Touch Bar; null leaves the question to the terminal. */
export function decisionFor(choice, ask, input) {
  let decision = null;
  if (choice === 'deny') decision = { behavior: 'deny', message: DENIED, ...(ask.tool === 'claude' && { interrupt: true }) }; // like No in the terminal: stop and wait for the user
  if (choice === 'allow' && ask.safe) decision = { behavior: 'allow' };
  if (choice === 'always' && ask.always) decision = { behavior: 'allow', updatedPermissions: [input.permission_suggestions[0]] };
  return decision && { hookSpecificOutput: { hookEventName: 'PermissionRequest', decision } };
}

// ---- Hook settings of the tools ----

const OURS = 'touchbar-layers';
// Cursor lists its hooks directly, Claude Code and Codex in groups.
const isOurs = (entry) => (entry?.hooks ?? [entry]).some((h) => /session-hook\.mjs" (claude|codex|cursor)$/.test(h?.command ?? ''));

/** Settings without our hooks. Other hooks stay as they are; `{}` when nothing else was in the file. */
export function removeHooks(tool, settings) {
  const out = { ...settings };
  if (tool === 'antigravity') { delete out[OURS]; return out; }
  if (!out.hooks) return out;
  const hooks = {};
  for (const [event, groups] of Object.entries(out.hooks)) {
    if (!Array.isArray(groups)) { hooks[event] = groups; continue; }
    const rest = groups.filter((g) => !isOurs(g));
    if (rest.length || !groups.length) hooks[event] = rest;
  }
  if (Object.keys(hooks).length) out.hooks = hooks; else delete out.hooks;
  if (tool === 'cursor' && Object.keys(out).join() === 'version') delete out.version; // the file held nothing else
  return out;
}

/** Settings with our hooks added after the existing ones. Running it again changes nothing. */
export function addHooks(tool, settings, command) {
  const out = removeHooks(tool, settings);
  // In the background, so that a busy Mac never holds up the tool. Not possible for a question, which needs the answer, and for
  // SessionEnd, whose background hooks would be stopped with the session. Antigravity and Cursor have no background hooks.
  const handler = (event) => {
    const h = { type: 'command', command: `${command} ${tool}`, timeout: 5 };
    if (EVENTS[tool][event] === 'ask') return { ...h, timeout: ASK_SECONDS[tool] + 10 };
    if (event === 'SessionEnd') return { ...h, timeout: 3 };
    if (tool !== 'claude' && tool !== 'codex') return h;
    return { ...h, timeout: tool === 'codex' && event === 'Interrupt' ? 3 : 60, async: true }; // 3 is the most Codex allows there
  };
  const events = Object.keys(EVENTS[tool]);
  if (tool === 'antigravity') {
    out[OURS] = Object.fromEntries(events.map((e) => [e, [handler(e)]]));
  } else {
    if (tool === 'cursor') out.version ??= 1;
    out.hooks = { ...out.hooks };
    for (const e of events) out.hooks[e] = [...(out.hooks[e] ?? []), tool === 'cursor' ? handler(e) : { hooks: [handler(e)] }];
  }
  return out;
}
