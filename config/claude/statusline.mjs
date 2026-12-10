// Claude Code status line:
// model effort | folder | branch ahead/behind +changes | context bar | +lines -lines | session time, cost | 5h / 7d usage
// Reads the session JSON on stdin and prints one line. Must stay fast and never throw.
import { execFileSync } from 'node:child_process';
import { basename } from 'node:path';

// Catppuccin Mocha (truecolor)
const rgb = (hex) => `\x1b[38;2;${parseInt(hex.slice(1, 3), 16)};${parseInt(hex.slice(3, 5), 16)};${parseInt(hex.slice(5, 7), 16)}m`;
const c = {
  reset: '\x1b[0m',
  dim: rgb('#6c7086'),
  sub: rgb('#a6adc8'),
  mauve: rgb('#cba6f7'),
  blue: rgb('#89b4fa'),
  lavender: rgb('#b4befe'),
  green: rgb('#a6e3a1'),
  yellow: rgb('#f9e2af'),
  peach: rgb('#fab387'),
  red: rgb('#f38ba8'),
};

let raw = '';
process.stdin.setEncoding('utf8');
process.stdin.on('data', (d) => (raw += d));
process.stdin.on('end', () => {
  try {
    process.stdout.write(render(JSON.parse(raw || '{}')));
  } catch {
    process.stdout.write('claude');
  }
});

function git(cwd, args) {
  try {
    return execFileSync('git', args, { cwd, encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'], timeout: 800 }).trim();
  } catch {
    return '';
  }
}

const level = (pct) => (pct >= 80 ? c.red : pct >= 60 ? c.yellow : c.green);

function bar(pct) {
  const filled = Math.round(Math.min(100, Math.max(0, pct)) / 10);
  const col = level(pct);
  return `${col}${'▰'.repeat(filled)}${c.dim}${'▱'.repeat(10 - filled)}${c.reset} ${col}${Math.round(pct)}%${c.reset}`;
}

function duration(ms) {
  const m = Math.floor(ms / 60000);
  if (m < 1) return '<1m';
  if (m < 60) return `${m}m`;
  return `${Math.floor(m / 60)}h${String(m % 60).padStart(2, '0')}m`;
}

function render(d) {
  const sep = ` ${c.dim}|${c.reset} `;
  const parts = [];
  const dir = d.workspace?.current_dir || d.cwd || process.cwd();

  const effort = d.effort?.level;
  parts.push(`${c.mauve}${d.model?.display_name ?? 'Claude'}${c.reset}${effort ? ` ${c.sub}${effort}${c.reset}` : ''}`);
  parts.push(`${c.lavender}${basename(dir)}${c.reset}`);

  const branch = git(dir, ['branch', '--show-current']);
  if (branch) {
    let g = `${c.blue}${branch}${c.reset}`;
    const counts = git(dir, ['rev-list', '--left-right', '--count', 'HEAD...@{u}']).split(/\s+/).map(Number);
    if (counts.length === 2) {
      if (counts[0]) g += ` ${c.peach}⇡${counts[0]}${c.reset}`;
      if (counts[1]) g += ` ${c.red}⇣${counts[1]}${c.reset}`;
    }
    const changes = git(dir, ['status', '--porcelain']).split('\n').filter(Boolean).length;
    if (changes) g += ` ${c.yellow}+${changes}${c.reset}`;
    parts.push(g);
  }

  const pct = d.context_window?.used_percentage;
  if (typeof pct === 'number') parts.push(`${c.dim}ctx${c.reset} ${bar(pct)}`);

  const added = d.cost?.total_lines_added ?? 0;
  const removed = d.cost?.total_lines_removed ?? 0;
  if (added || removed) parts.push(`${c.green}+${added}${c.reset} ${c.red}-${removed}${c.reset}`);

  const time = [];
  if (typeof d.cost?.total_duration_ms === 'number') time.push(duration(d.cost.total_duration_ms));
  if (typeof d.cost?.total_cost_usd === 'number' && d.cost.total_cost_usd > 0) time.push(`$${d.cost.total_cost_usd.toFixed(2)}`);
  if (time.length) parts.push(`${c.dim}${time.join(' ')}${c.reset}`);

  const usage = [];
  const five = d.rate_limits?.five_hour?.used_percentage;
  if (typeof five === 'number') usage.push(`${c.dim}5h${c.reset} ${five >= 60 ? level(five) : c.sub}${Math.round(five)}%${c.reset}`);
  const week = d.rate_limits?.seven_day?.used_percentage;
  if (typeof week === 'number' && week >= 50) usage.push(`${c.dim}7d${c.reset} ${level(week)}${Math.round(week)}%${c.reset}`);
  if (usage.length) parts.push(usage.join(' '));

  return parts.join(sep);
}
