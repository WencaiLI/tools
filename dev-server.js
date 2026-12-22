const http = require('http');
const fs = require('fs');
const path = require('path');
const url = require('url');

const rootDir = process.cwd();
const port = Number(process.argv[2] || process.env.PORT || 8099);

const mimeTypes = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8',
  '.svg': 'image/svg+xml',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.webp': 'image/webp'
};

function safeResolveUrlPath(requestPath) {
  const decoded = decodeURIComponent(requestPath || '/');
  const stripped = decoded.replace(/^[\\/]+/, '');
  const abs = path.resolve(rootDir, stripped);
  const normalizedRoot = path.resolve(rootDir) + path.sep;
  if (!abs.startsWith(normalizedRoot)) return null;
  return abs;
}

function send(res, statusCode, headers, body) {
  res.writeHead(statusCode, headers);
  res.end(body);
}

function sendFile(res, filePath) {
  fs.stat(filePath, (err, st) => {
    if (err || !st.isFile()) {
      send(res, 404, { 'content-type': 'text/plain; charset=utf-8' }, 'Not Found');
      return;
    }
    const ext = path.extname(filePath).toLowerCase();
    const ct = mimeTypes[ext] || 'application/octet-stream';
    res.writeHead(200, {
      'content-type': ct,
      'cache-control': 'no-cache'
    });
    fs.createReadStream(filePath).pipe(res);
  });
}

const sseClients = new Set();

function sseBroadcast(data) {
  for (const res of sseClients) {
    try {
      res.write(`data: ${data}\n\n`);
    } catch (_) {
    }
  }
}

function startWatcher() {
  const exts = new Set(['.html', '.js', '.css']);
  let lastSig = '';

  setInterval(() => {
    fs.readdir(rootDir, (err, items) => {
      if (err) return;
      const files = items
        .filter(name => exts.has(path.extname(name).toLowerCase()) || name === 'mermaid.min.js')
        .map(name => path.join(rootDir, name));

      let parts = [];
      let pending = files.length;
      if (!pending) return;

      files.forEach(fp => {
        fs.stat(fp, (e, st) => {
          if (!e && st && st.isFile()) parts.push(fp + ':' + st.mtimeMs);
          pending -= 1;
          if (pending === 0) {
            parts.sort();
            const sig = parts.join('|');
            if (lastSig && sig !== lastSig) sseBroadcast('reload');
            lastSig = sig;
          }
        });
      });
    });
  }, 500);

  setInterval(() => {
    for (const res of sseClients) {
      try {
        res.write(`: ping ${Date.now()}\n\n`);
      } catch (_) {
      }
    }
  }, 15000);
}

const server = http.createServer((req, res) => {
  const parsed = url.parse(req.url || '/');
  const pathname = parsed.pathname || '/';

  if (pathname === '/__events') {
    res.writeHead(200, {
      'content-type': 'text/event-stream; charset=utf-8',
      'cache-control': 'no-cache',
      'connection': 'keep-alive',
      'access-control-allow-origin': '*'
    });
    res.write('retry: 1000\n\n');
    sseClients.add(res);
    req.on('close', () => {
      sseClients.delete(res);
      try { res.end(); } catch (_) {}
    });
    return;
  }

  if (pathname === '/' || pathname === '') {
    send(res, 302, { location: '/Mermaid-Render-Export.html' }, '');
    return;
  }

  const abs = safeResolveUrlPath(pathname);
  if (!abs) {
    send(res, 403, { 'content-type': 'text/plain; charset=utf-8' }, 'Forbidden');
    return;
  }

  sendFile(res, abs);
});

server.listen(port, '127.0.0.1', () => {
  process.stdout.write(`Dev server: http://127.0.0.1:${port}/\n`);
});

startWatcher();

