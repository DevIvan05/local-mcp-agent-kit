#!/usr/bin/env node
'use strict';

// Minimal MCP stdio initialize probe used by mcp-setup/verify-setup.ps1.
// Reads stdout line-by-line until the actual JSON-RPC initialize response
// (id === 1 with result.serverInfo) arrives, ignoring any cold-start banner lines.

const { spawn } = require('child_process');

const wrapperPath = process.argv[2];
if (!wrapperPath) {
  console.log('ERR:Missing wrapper path');
  process.exit(2);
}

const child = spawn(process.execPath, [wrapperPath], {
  stdio: ['pipe', 'pipe', 'pipe']
});

let buf = '';
const timer = setTimeout(() => {
  try { child.kill(); } catch {}
  console.log('TIMEOUT');
  process.exit(1);
}, 10000);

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
        clearTimeout(timer);
        try { child.kill(); } catch {}
        console.log(JSON.stringify(msg));
        process.exit(0);
      }
    } catch {
      // Ignore non-JSON startup noise lines and keep reading
    }
  }
});

child.on('error', (err) => {
  clearTimeout(timer);
  console.log('ERR:' + err.message);
  process.exit(1);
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
