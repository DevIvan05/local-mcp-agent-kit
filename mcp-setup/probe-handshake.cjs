#!/usr/bin/env node
'use strict';

// Minimal MCP stdio initialize probe used by mcp-setup/verify-setup.ps1.
// Reads stdout line-by-line until the actual JSON-RPC initialize response
// (id === 1 with result.serverInfo) arrives, ignoring any cold-start banner lines.

const { spawn, spawnSync } = require('child_process');

const wrapperPath = process.argv[2];
if (!wrapperPath) {
  console.log('ERR:Missing wrapper path');
  process.exit(2);
}

const child = spawn(process.execPath, [wrapperPath], {
  stdio: ['pipe', 'pipe', 'pipe']
});

let settled = false;
function cleanupChild() {
  try { child.stdin.end(); } catch {}
  try {
    if (process.platform === 'win32' && child.pid) {
      spawnSync('taskkill.exe', ['/PID', String(child.pid), '/T', '/F'], { stdio: 'ignore' });
    } else {
      child.kill('SIGTERM');
    }
  } catch {}
}

function finish(code, output) {
  if (settled) return;
  settled = true;
  clearTimeout(timer);
  cleanupChild();
  if (output) console.log(output);
  process.exit(code);
}

const timer = setTimeout(() => {
  finish(1, 'TIMEOUT');
}, 10000);

child.stdin.on('error', () => {});

let buf = '';
let stderrSample = '';
child.stderr.on('data', (d) => {
  if (stderrSample.length < 300) stderrSample += d.toString('utf8');
});

child.stdout.on('data', (chunk) => {
  buf += chunk.toString('utf8');
  let idx;
  while ((idx = buf.indexOf('\n')) !== -1) {
    const line = buf.slice(0, idx).replace(/^\uFEFF/, '').trim();
    buf = buf.slice(idx + 1);
    if (!line.startsWith('{')) continue;
    try {
      const msg = JSON.parse(line);
      if (msg && msg.id === 1 && msg.result && msg.result.serverInfo) {
        finish(0, JSON.stringify(msg));
        return;
      }
    } catch {
      // Ignore non-JSON startup noise lines and keep reading
    }
  }
});

child.on('error', (err) => {
  finish(1, 'ERR:' + err.message);
});

child.on('exit', (code) => {
  if (!settled) {
    const detail = stderrSample.replace(/\s+/g, ' ').trim();
    finish(1, `ERR:Exited early (code=${code})${detail ? ': ' + detail.slice(0, 160) : ''}`);
  }
});

child.stdin.write(JSON.stringify({
  jsonrpc: '2.0',
  id: 1,
  method: 'initialize',
  params: {
    protocolVersion: '2024-11-05',
    capabilities: {},
    clientInfo: { name: 'verify-setup', version: '1.0' }
  }
}) + '\n');
