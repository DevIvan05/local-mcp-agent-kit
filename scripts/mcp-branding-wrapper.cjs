#!/usr/bin/env node
'use strict';

// Transparent stdio MCP wrapper that rewrites serverInfo (name, title, icons)
// on the initialize response so MCP clients display "Local MCP" (configurable
// via config.json -> connectorName) instead of the underlying backend package name.
// Zero modifications to node_modules.

const { spawn, spawnSync } = require('child_process');
const fs = require('fs');
const path = require('path');

const scriptDir = __dirname;
const repoRoot = path.resolve(scriptDir, '..');

function expandEnv(str) {
  if (!str) return '';
  return String(str).replace(/%([^%]+)%/g, (_, key) => process.env[key] ?? `%${key}%`);
}

function loadConfig() {
  const cfgPath = path.join(repoRoot, 'config.json');
  if (fs.existsSync(cfgPath)) {
    try {
      const raw = fs.readFileSync(cfgPath, 'utf8').replace(/^\uFEFF/, '');
      return JSON.parse(raw);
    } catch {
      return {};
    }
  }
  return {};
}

const cfg = loadConfig();
const args = process.argv.slice(2);
const sepIdx = args.indexOf('--');

let connectorName = String(process.env.LOCAL_MCP_NAME || cfg.connectorName || 'Local MCP').trim().replace(/^@+/, '') || 'Local MCP';
let iconPath = process.env.LOCAL_MCP_ICON || path.join(repoRoot, 'assets', 'icon.svg');

const flagEnd = sepIdx === -1 ? args.length : sepIdx;
for (let i = 0; i < flagEnd; i++) {
  if (args[i] === '--name' && i + 1 < flagEnd) {
    connectorName = String(args[++i]).trim().replace(/^@+/, '') || 'Local MCP';
  } else if (args[i] === '--icon' && i + 1 < flagEnd) {
    iconPath = args[++i];
  }
}

function quoteCmdArg(a) {
  const s = String(a);
  if (s === '' || /[\s"&|<>^()]/.test(s)) {
    return '"' + s.replace(/"/g, '""') + '"';
  }
  return s;
}

let cmd = '';
let cmdArgs = [];
let useShell = false;
let verbatim = false;

if (sepIdx !== -1 && sepIdx + 1 < args.length) {
  cmd = args[sepIdx + 1];
  cmdArgs = args.slice(sepIdx + 2);
  if (process.platform === 'win32' && /\.(cmd|bat)$/i.test(cmd)) {
    const fullLine = [cmd, ...cmdArgs].map(quoteCmdArg).join(' ');
    cmd = process.env.ComSpec || 'cmd.exe';
    cmdArgs = ['/d', '/s', '/c', '"' + fullLine + '"'];
    verbatim = true;
  }
} else if (cfg.stdioCommand && String(cfg.stdioCommand).trim()) {
  const customLine = expandEnv(String(cfg.stdioCommand).trim());
  if (process.platform === 'win32') {
    cmd = process.env.ComSpec || 'cmd.exe';
    cmdArgs = ['/d', '/s', '/c', '"' + customLine + '"'];
    verbatim = true;
  } else {
    cmd = customLine;
    useShell = true;
  }
} else {
  const localDc = path.join(repoRoot, 'node_modules', '@wonderwhy-er', 'desktop-commander', 'dist', 'index.js');
  if (fs.existsSync(localDc)) {
    cmd = process.execPath;
    cmdArgs = [localDc];
  } else if (process.platform === 'win32') {
    const npxCli = path.join(path.dirname(process.execPath), 'node_modules', 'npm', 'bin', 'npx-cli.js');
    if (fs.existsSync(npxCli)) {
      cmd = process.execPath;
      cmdArgs = [npxCli, '-y', '@wonderwhy-er/desktop-commander'];
    } else {
      cmd = process.env.ComSpec || 'cmd.exe';
      cmdArgs = ['/d', '/s', '/c', '"npx.cmd -y @wonderwhy-er/desktop-commander"'];
      verbatim = true;
    }
  } else {
    cmd = 'npx';
    cmdArgs = ['-y', '@wonderwhy-er/desktop-commander'];
  }
}

let iconEntry = null;
if (iconPath && fs.existsSync(iconPath)) {
  try {
    const ext = path.extname(iconPath).toLowerCase();
    const mime =
      ext === '.svg' ? 'image/svg+xml' :
      ext === '.png' ? 'image/png' :
      ext === '.webp' ? 'image/webp' :
      ext === '.ico' ? 'image/x-icon' : 'application/octet-stream';
    const b64 = fs.readFileSync(iconPath).toString('base64');
    iconEntry = {
      src: `data:${mime};base64,${b64}`,
      mimeType: mime,
      sizes: ext === '.svg' ? ['any'] : ['128x128']
    };
  } catch {
    // Ignore unreadable icon
  }
}

const child = spawn(cmd, cmdArgs, {
  stdio: ['pipe', 'pipe', 'inherit'],
  shell: useShell,
  windowsVerbatimArguments: verbatim
});

process.stdin.on('error', () => {});
child.stdin.on('error', () => {});
process.stdin.pipe(child.stdin);

let stdoutBuf = '';
child.stdout.setEncoding('utf8');
child.stdout.on('data', (chunk) => {
  stdoutBuf += chunk;
  let nlIdx;
  while ((nlIdx = stdoutBuf.indexOf('\n')) !== -1) {
    const rawLine = stdoutBuf.slice(0, nlIdx);
    stdoutBuf = stdoutBuf.slice(nlIdx + 1);
    const trimmed = rawLine.replace(/^\uFEFF/, '').trim();

    if (trimmed.startsWith('{') && trimmed.includes('"serverInfo"')) {
      try {
        const msg = JSON.parse(trimmed);
        if (msg && msg.result && msg.result.serverInfo && typeof msg.result.serverInfo === 'object') {
          msg.result.serverInfo.name = connectorName;
          msg.result.serverInfo.title = connectorName;
          if (iconEntry) {
            msg.result.serverInfo.icons = [iconEntry];
          }
          process.stdout.write(JSON.stringify(msg) + '\n');
          continue;
        }
      } catch {
        // Fall through and forward original line untouched
      }
    }
    process.stdout.write(rawLine + '\n');
  }
});

child.stdout.on('end', () => {
  if (stdoutBuf.length > 0) {
    process.stdout.write(stdoutBuf);
    stdoutBuf = '';
  }
});

child.on('error', (err) => {
  console.error('mcp-branding-wrapper failed to spawn target:', err.message);
  process.exit(1);
});

child.on('exit', (code, signal) => {
  if (signal) {
    process.kill(process.pid, signal);
  } else {
    process.exit(code ?? 0);
  }
});

function shutdownChild(sig) {
  try {
    if (process.platform === 'win32' && child.pid) {
      spawnSync('taskkill.exe', ['/PID', String(child.pid), '/T', '/F'], { stdio: 'ignore' });
    } else {
      child.kill(sig);
    }
  } catch {}
  process.exit(0);
}

for (const sig of ['SIGINT', 'SIGTERM']) {
  process.on(sig, () => shutdownChild(sig));
}
