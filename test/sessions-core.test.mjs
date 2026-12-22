import test from 'node:test';
import assert from 'node:assert/strict';
import { promises as fs } from 'node:fs';
import { spawnSync } from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import { parseEvent, nextSession, locate, addHooks, removeHooks, askFor, decisionFor, EVENTS } from '../lib/sessions-core.mjs';

const where = { pid: 10, tty: 'ttys001', app: '/T.app' };
const claude = (hook_event_name, more = {}) => ({ session_id: 's1', cwd: '/p/app', hook_event_name, ...more });
const run = (tool, events) => events.reduce((prev, e, i) => nextSession(prev, parseEvent(tool, e), where, `t${i}`), null);
const bash = (command) => ({ tool_name: 'Bash', tool_input: { command } });

test('a turn goes ready, working, waiting, working, ready', () => {
  const turn = [claude('SessionStart'), claude('UserPromptSubmit'), claude('PermissionRequest', bash('ls')), claude('PostToolUse', bash('ls')), claude('Stop')];
  assert.deepEqual(turn.map((_, i) => run('claude', turn.slice(0, i + 1)).state), ['ready', 'working', 'waiting', 'working', 'ready']);
});

test('another call finishing does not end the wait', () => {
  const s = run('claude', [claude('UserPromptSubmit'), claude('PermissionRequest', bash('rm x')), claude('PostToolUse', bash('ls'))]);
  assert.equal(s.state, 'waiting');
});

test('a question ends when its answer comes back in the input', () => {
  const q = { questions: [{ question: 'Red or Blue?' }] };
  const s = run('claude', [claude('PermissionRequest', { tool_name: 'AskUserQuestion', tool_input: q }),
    claude('PostToolUse', { tool_name: 'AskUserQuestion', tool_input: { ...q, answers: { 'Red or Blue?': 'Blue' } } })]);
  assert.equal(s.state, 'working');
});

test('Esc on a permission prompt ends the wait, the end of the session removes it', () => {
  const asked = [claude('UserPromptSubmit'), claude('PermissionRequest', bash('ls'))];
  assert.equal(run('claude', [...asked, claude('Interrupt')]).state, 'ready');
  assert.equal(run('codex', [...asked, claude('SessionEnd')]), null);
});

test('compacting in the middle of a turn keeps the state', () => {
  assert.equal(run('claude', [claude('UserPromptSubmit'), claude('SessionStart', { source: 'compact' })]).state, 'working');
});

test('a session keeps the folder it was started in', () => {
  assert.equal(run('claude', [claude('SessionStart'), claude('Stop', { cwd: '/p/app/sub' })]).cwd, '/p/app');
});

test('hooks that arrive late do not undo newer ones', () => {
  const at = (steps) => steps.reduce((prev, [t, e]) => nextSession(prev, parseEvent('claude', e), where, t), null);
  const asks = claude('PermissionRequest', bash('ls'));
  assert.equal(at([['t2', asks], ['t1', claude('UserPromptSubmit')]]).state, 'waiting');
  const p1 = { prompt_id: 'p1' };
  assert.equal(at([['t1', { ...asks, ...p1 }], ['t2', claude('UserPromptSubmit', p1)]]).state, 'waiting'); // even when it was started later
  assert.equal(at([['t0', claude('SessionStart')], ['t1', claude('Stop', p1)], ['t2', claude('UserPromptSubmit', { prompt_id: 'p2' })]]).state, 'working');
  assert.equal(at([['t1', claude('UserPromptSubmit')], ['t5', claude('Stop')], ['t3', claude('PostToolUse', bash('ls'))]]).state, 'ready');
  assert.equal(at([['t0', claude('SessionStart')], ['t5', claude('Stop')], ['t1', claude('UserPromptSubmit')]]).state, 'ready');
  assert.equal(at([['t1', claude('UserPromptSubmit')], ['t3', claude('SessionEnd')], ['t2', claude('Stop')]]), null);
  assert.equal(at([['t0', claude('SessionStart')], ['t1', claude('Stop')], ['t3', claude('UserPromptSubmit')], ['t2', claude('PostToolUse', bash('ls'))]]).state, 'working');
});

test('only questions and the end of a session hold up the tool', () => {
  for (const tool of ['claude', 'codex']) {
    const { hooks } = addHooks(tool, {}, 'x session-hook.mjs"');
    assert.deepEqual(Object.keys(hooks).filter((e) => !hooks[e][0].hooks[0].async), ['PermissionRequest', 'SessionEnd']);
  }
});

test('since moves only when the state changes', () => {
  const s = run('claude', [claude('UserPromptSubmit'), claude('PostToolUse', bash('a')), claude('PostToolUse', bash('b'))]);
  assert.equal(s.since, 't0');
  assert.equal(s.at, 't2');
});

test('no command, prompt or answer reaches the stored state', () => {
  const s = run('claude', [claude('UserPromptSubmit', { prompt: 'SECRET1' }), claude('PermissionRequest', bash('curl SECRET2'))]);
  assert.ok(!JSON.stringify(s).includes('SECRET'));
});

test('Antigravity: camelCase events, subagents are skipped', () => {
  const e = { conversationId: 'c1', hookEventName: 'PreInvocation', workspacePaths: ['/p/x'], cwd: '' };
  assert.equal(run('antigravity', [e]).cwd, '/p/x');
  assert.equal(run('antigravity', [e]).state, 'working');
  assert.equal(parseEvent('antigravity', { ...e, rootConversationId: 'other' }), null);
});

test('Cursor: folder from workspace_roots, no waiting state', () => {
  const e = (hook_event_name) => ({ session_id: 'c1', hook_event_name, workspace_roots: ['/p/x'] });
  assert.equal(run('cursor', [e('sessionStart'), e('beforeSubmitPrompt')]).state, 'working');
  assert.equal(run('cursor', [e('beforeSubmitPrompt'), e('stop')]).state, 'ready');
  assert.equal(run('cursor', [e('beforeSubmitPrompt')]).cwd, '/p/x');
  assert.equal(run('cursor', [e('beforeSubmitPrompt'), e('sessionEnd')]), null);
});

test('unknown events and ids that are not safe file names are ignored', () => {
  assert.equal(parseEvent('claude', claude('PreToolUse')), null);
  assert.equal(parseEvent('claude', claude('Stop', { session_id: '../../x' })), null);
  assert.equal(parseEvent('claude', null), null);
  assert.equal(parseEvent('other', claude('Stop')), null);
});

test('locate finds the terminal and the app, and skips runs without a terminal', () => {
  const ps = `  705     1 ??       /Applications/My Term.app/Contents/MacOS/Term
  800   705 ttys003  login
  801   800 ttys003  -zsh
  900   801 ttys003  claude
  950   900 ??       /bin/zsh
  951   950 ??       claude
  970   801 ttys004  /x/bin/agy`;
  assert.deepEqual(locate(ps, 900, 'claude'), { pid: 900, tty: 'ttys003', app: '/Applications/My Term.app' });
  assert.equal(locate(ps, 951, 'claude'), null);
  assert.equal(locate(ps, 801, 'claude'), null);
  assert.equal(locate(ps, 970, 'antigravity').tty, 'ttys004');
});

const ask = (tool, more) => { const e = claude('PermissionRequest', more); return [askFor(parseEvent(tool, e), e), e]; };
const rule = (ruleContent) => ({ permission_suggestions: [{ type: 'addRules', behavior: 'allow', destination: 'localSettings', rules: [{ toolName: 'Bash', ruleContent }] }] });

test('a question shows the command and what "always" would allow', () => {
  const [a, e] = ask('claude', { ...bash('npm view x'), ...rule('npm view *') });
  assert.deepEqual([a.text, a.safe, a.always], ['npm view x', true, { kind: 'rule', text: 'npm view *' }]);
  assert.deepEqual(decisionFor('always', a, e).hookSpecificOutput.decision, { behavior: 'allow', updatedPermissions: e.permission_suggestions });
  assert.deepEqual(decisionFor('allow', a, e).hookSpecificOutput.decision, { behavior: 'allow' });
  assert.equal(decisionFor('deny', a, e).hookSpecificOutput.decision.interrupt, true);
  assert.equal(ask('claude', { ...bash('ls'), ...rule('x'.repeat(201)) })[0].always, null);
  assert.equal(ask('claude', { ...bash('ls'), permission_suggestions: [{ type: 'setMode', mode: 'bypassPermissions' }] })[0].always, null);
});

test('no Allow for a command that is not shown in full', () => {
  for (const command of [`echo ${'x'.repeat(200)}`, 'ls\nrm -rf ~', 'ls \u202e rm', 'ls\u200b']) {
    const [a, e] = ask('claude', { ...bash(command), ...rule('ls *') });
    assert.equal(a.safe, false);
    assert.equal(decisionFor('allow', a, e), null);
    assert.equal(decisionFor('always', a, e), null);
    assert.equal(decisionFor('deny', a, e).hookSpecificOutput.decision.behavior, 'deny');
  }
});

test('Codex: no "always" and only the fields it accepts', () => {
  const [a, e] = ask('codex', { ...bash('touch x'), ...rule('touch *') });
  assert.equal(a.always, null);
  assert.deepEqual(Object.keys(decisionFor('deny', a, e).hookSpecificOutput.decision), ['behavior', 'message']);
  assert.equal(ask('codex', { tool_name: 'apply_patch', tool_input: { command: '*** Begin Patch\n*** Update File: /p/app/a.js\n+x\n*** End Patch' } })[0].text, 'Edit a.js');
});

test('no answer, an unknown one, a plan and other events leave it to the terminal', () => {
  const [a, e] = ask('claude', bash('ls'));
  for (const c of [null, '', 'yes']) assert.equal(decisionFor(c, a, e), null);
  assert.equal(ask('claude', { tool_name: 'ExitPlanMode', tool_input: {} })[0], null);
  assert.equal(askFor(parseEvent('claude', claude('Stop')), claude('Stop')), null);
});

test('hooks go in next to existing ones and come out without a trace', () => {
  const mine = { model: 'opus', hooks: { Stop: [{ hooks: [{ type: 'command', command: 'say done' }] }], PreToolUse: [] } };
  const cmd = '"node" "/x/touchbar-layers/runtime/scripts/session-hook.mjs"';
  for (const tool of ['claude', 'codex']) {
    const added = addHooks(tool, mine, cmd);
    assert.equal(added.hooks.Stop.length, 2);
    assert.equal(added.hooks.Stop[0].hooks[0].command, 'say done');
    assert.deepEqual(addHooks(tool, added, cmd), added);
    assert.deepEqual(removeHooks(tool, added), mine);
    assert.deepEqual(removeHooks(tool, addHooks(tool, {}, cmd)), {});
  }
  const cursor = { version: 1, hooks: { stop: [{ command: './audit.sh' }] } };
  const both = addHooks('cursor', cursor, cmd);
  assert.deepEqual(both.hooks.stop.map((h) => h.command), ['./audit.sh', `${cmd} cursor`]);
  assert.deepEqual(removeHooks('cursor', both), cursor);
  assert.equal(addHooks('cursor', {}, cmd).version, 1);
  assert.deepEqual(removeHooks('cursor', addHooks('cursor', {}, cmd)), {});
  const other = { lint: { Stop: [] } };
  const added = addHooks('antigravity', other, cmd);
  assert.deepEqual(Object.keys(added['touchbar-layers']), Object.keys(EVENTS.antigravity));
  assert.deepEqual(removeHooks('antigravity', added), other);
});

test('setup keeps a broken settings file and the mode of a good one', async (t) => {
  const home = await fs.mkdtemp(path.join(os.tmpdir(), 'tbl-'));
  t.after(() => fs.rm(home, { recursive: true }));
  const env = { ...process.env, HOME: home, CODEX_HOME: '' };
  const setup = (mode) => spawnSync(process.execPath, ['scripts/session-hooks-setup.mjs', mode], { env, encoding: 'utf8' });
  await fs.mkdir(path.join(home, '.claude'));
  await fs.mkdir(path.join(home, '.codex'));
  const settings = path.join(home, '.claude/settings.json');
  await fs.writeFile(settings, '{ broken');
  const r = setup('add');
  assert.equal(r.status, 1);
  assert.equal(r.stdout.trim(), 'Codex');
  assert.equal(await fs.readFile(settings, 'utf8'), '{ broken');
  await fs.writeFile(settings, '{"model":"opus"}', { mode: 0o600 });
  await fs.chmod(settings, 0o640);
  assert.equal(setup('remove').status, 0);
  assert.equal(setup('refresh').stdout, ''); // not connected: an update changes nothing
  assert.deepEqual(JSON.parse(await fs.readFile(settings, 'utf8')), { model: 'opus' });
  assert.equal(setup('add').status, 0);
  await fs.writeFile(settings, '{"model":"opus"}');
  assert.equal(setup('refresh').stdout.trim(), 'Claude Code');
  assert.equal((await fs.stat(settings)).mode & 0o777, 0o640);
  assert.equal(setup('add').stdout, '');
  assert.equal(setup('remove').status, 0);
  assert.deepEqual(JSON.parse(await fs.readFile(settings, 'utf8')), { model: 'opus' });
  assert.equal(await fs.stat(path.join(home, '.codex/hooks.json')).catch(() => null), null);
  assert.equal(await fs.stat(path.join(home, '.gemini')).catch(() => null), null);
});

test('the hook stays silent and succeeds on bad input', () => {
  const hook = (tool, input) => spawnSync(process.execPath, ['scripts/session-hook.mjs', tool], { input, encoding: 'utf8' });
  assert.deepEqual([hook('claude', 'nonsense')].map((r) => [r.status, r.stdout, r.stderr])[0], [0, '', '']);
  assert.equal(hook('antigravity', '').stdout, '{}');
});
