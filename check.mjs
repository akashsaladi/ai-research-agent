// Tries every research source that needs no login and prints what works.
//   node check.mjs
import { spawn } from 'node:child_process';
import { existsSync } from 'node:fs';
import { homedir } from 'node:os';
import { join } from 'node:path';

const LIMIT = 60_000;
// More at once makes slow laptops miss the limit.
const AT_ONCE = 4;
const home = homedir();
const engine = join(home, '.agents', 'skills', 'last30days', 'scripts', 'last30days.py');
const env = { ...process.env, AGENT_REACH_LANG: 'en', PYTHONUTF8: '1' };

// Every command here is fixed text, so going through the shell is safe. npm tools on Windows need it.
function run(command) {
  return new Promise((done) => {
    const p = spawn(command, { shell: true, env, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'], detached: process.platform !== 'win32' });
    let out = '';
    let late = false;
    const timer = setTimeout(() => {
      late = true;
      if (process.platform === 'win32') spawn('taskkill', ['/pid', String(p.pid), '/t', '/f'], { stdio: 'ignore' });
      else try { process.kill(-p.pid, 'SIGKILL'); } catch {}
    }, LIMIT);
    p.stdout.on('data', (d) => (out += d));
    p.stderr.on('data', () => {});
    p.on('close', (code) => { clearTimeout(timer); done({ code, out, late }); });
  });
}

function answer({ out }) {
  let j;
  try { j = JSON.parse(out); } catch { return { ok: false, note: 'unexpected answer' }; }
  const found = j.items ?? j.data ?? [];
  if (j.ok && found.length) return { ok: true, note: `${found.length} results` };
  return { ok: false, note: j.error?.code ?? j.error?.message ?? 'nothing found' };
}
const version = (r) => ({ ok: r.code === 0, note: r.out.trim().split('\n')[0].slice(0, 60) || 'not found' });

const tests = [
  ['Tool', 'Node.js', 'node --version', version],
  ['Tool', 'uv', 'uv --version', version],
  ['Tool', 'OpenCLI', 'opencli --version', version],
  ['Tool', 'Agent Reach', 'agent-reach version', (r) => {
    try { const j = JSON.parse(r.out); return { ok: j.ok, note: j.result?.version ?? '' }; } catch { return { ok: false, note: 'not found' }; }
  }],
  ['Tool', 'Python 3.12+', 'uv python find ">=3.12"', (r) => ({ ok: r.code === 0, note: r.code === 0 ? 'found' : 'missing' })],
  ['Source', 'Web search', 'agent-reach web search "graph neural networks" --limit 3', answer],
  ['Source', 'GitHub', 'agent-reach github search "research agent" --limit 3', answer],
  ['Source', 'YouTube', 'agent-reach youtube search "machine learning" --limit 3', answer],
  ['Source', 'Hacker News', 'opencli hackernews top --limit 3 -f json', answer],
  ['Source', 'Stack Overflow', 'opencli stackoverflow search "python asyncio" --limit 3 -f json', answer],
  ['Source', 'arXiv', 'opencli arxiv search "graph neural networks" --limit 3 -f json', answer],
  ['Source', 'OpenAlex', 'opencli openalex search "graph neural networks" --limit 3 -f json', answer],
  ['Source', 'Semantic Scholar', 'opencli semanticscholar search "graph neural networks" --limit 3 -f json', answer],
  ['Source', 'Reddit', 'agent-reach reddit search "machine learning project" --limit 3', answer],
  ['Browser', 'Chrome bridge', 'opencli doctor -f json', (r) => {
    try { const on = JSON.parse(r.out).data.extensionConnected; return { ok: on, note: on ? 'connected' : 'not connected (optional)' }; } catch { return { ok: false, note: 'no answer' }; }
  }],
];
const skills = ['internet-research', 'agent-reach', 'opencli-usage', 'opencli-browser', 'last30days'];

const rows = [];
const queue = tests.entries();
console.log('Checking, this can take two minutes...\n');
await Promise.all(Array.from({ length: AT_ONCE }, async () => {
  for (const [i, [kind, name, command, read]] of queue) {
    const r = await run(command);
    rows[i] = { kind, name, late: r.late, ...(r.late ? { ok: false, note: 'no answer in time' } : read(r)) };
  }
}));
for (const s of skills) {
  const missing = [['Claude Code', '.claude'], ['Codex', '.agents']].filter(([, d]) => !existsSync(join(home, d, 'skills', s, 'SKILL.md'))).map(([n]) => n);
  rows.push({ kind: 'Skill', name: s, ok: !missing.length, note: missing.length ? `missing for ${missing.join(' and ')}` : 'Claude Code and Codex' });
}
if (existsSync(engine)) {
  const r = await run(`uv run --no-project --python ">=3.12" python "${engine}" --diagnose`);
  rows.push({ kind: 'Tool', name: 'Last30Days', late: r.late, ok: r.code === 0, note: r.late ? 'no answer in time' : r.code === 0 ? 'engine starts' : 'engine does not start' });
}

for (const r of rows) console.log(`${r.ok ? 'OK  ' : '--  '} ${r.kind.padEnd(8)} ${r.name.padEnd(18)} ${r.note}`);
const bad = rows.filter((r) => !r.ok && (r.kind === 'Tool' || r.kind === 'Skill'));
const slow = rows.filter((r) => r.late).length;
if (slow > 3) console.log(`\n${slow} checks got no answer in time. The computer or the connection may be busy: try again before changing anything.`);
else console.log(bad.length ? `\nRun the setup again. Problem with: ${bad.map((r) => r.name).join(', ')}` : '\nThe tools and skills are in place. A source marked -- may be down, limiting requests, or need a login.');
process.exitCode = bad.length ? 1 : 0;
