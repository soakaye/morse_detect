import fs from 'node:fs';
import http from 'node:http';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import zlib from 'node:zlib';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const ROOT_DIR = path.resolve(__dirname, '..', '..', 'build', 'web');
const PORT = Number.parseInt(process.env.PORT ?? '8080', 10);
const HOST = '0.0.0.0';

const MIME_TYPES = new Map([
  ['.css', 'text/css; charset=utf-8'],
  ['.gif', 'image/gif'],
  ['.html', 'text/html; charset=utf-8'],
  ['.ico', 'image/x-icon'],
  ['.jpeg', 'image/jpeg'],
  ['.jpg', 'image/jpeg'],
  ['.js', 'application/javascript; charset=utf-8'],
  ['.json', 'application/json; charset=utf-8'],
  ['.map', 'application/json; charset=utf-8'],
  ['.mjs', 'application/javascript; charset=utf-8'],
  ['.mp3', 'audio/mpeg'],
  ['.otf', 'font/otf'],
  ['.png', 'image/png'],
  ['.svg', 'image/svg+xml; charset=utf-8'],
  ['.ttf', 'font/ttf'],
  ['.txt', 'text/plain; charset=utf-8'],
  ['.wasm', 'application/wasm'],
  ['.wav', 'audio/wav'],
  ['.webp', 'image/webp'],
  ['.woff', 'font/woff'],
  ['.woff2', 'font/woff2'],
]);

const NO_CACHE_FILES = new Set([
  '/index.html',
  '/flutter_bootstrap.js',
  '/flutter_service_worker.js',
  '/manifest.json',
  '/version.json',
  '/precache_manifest.json',
]);

const HASHED_ASSET_PATTERN = /\.[0-9a-f]{8,}\./i;

function isCompressible(contentType) {
  return (
    contentType.startsWith('text/') ||
    contentType.startsWith('application/javascript') ||
    contentType.startsWith('application/json') ||
    contentType === 'application/wasm' ||
    contentType.startsWith('image/svg+xml')
  );
}

function getCacheControl(urlPath) {
  if (NO_CACHE_FILES.has(urlPath)) {
    return 'no-cache';
  }
  if (urlPath.startsWith('/canvaskit/')) {
    return 'public, max-age=86400';
  }
  if (HASHED_ASSET_PATTERN.test(path.posix.basename(urlPath))) {
    return 'public, max-age=31536000, immutable';
  }
  return 'public, max-age=86400';
}

function setSecurityHeaders(res) {
  res.setHeader('X-Content-Type-Options', 'nosniff');
  res.setHeader('Referrer-Policy', 'strict-origin-when-cross-origin');
  res.setHeader('Permissions-Policy', 'microphone=(self)');
}

function sendText(res, statusCode, body, isHead) {
  setSecurityHeaders(res);
  res.writeHead(statusCode, {
    'Content-Type': 'text/plain; charset=utf-8',
    'Cache-Control': 'no-cache',
  });
  res.end(isHead ? undefined : body);
}

function serveFile(req, res, filePath, urlPath, isHead) {
  const ext = path.extname(filePath).toLowerCase();
  const contentType = MIME_TYPES.get(ext) ?? 'application/octet-stream';
  const cacheControl = getCacheControl(urlPath);
  const acceptEncoding = req.headers['accept-encoding'] ?? '';
  const shouldGzip =
    isCompressible(contentType) &&
    acceptEncoding.includes('gzip');

  setSecurityHeaders(res);
  res.setHeader('Content-Type', contentType);
  res.setHeader('Cache-Control', cacheControl);
  res.setHeader('Vary', 'Accept-Encoding');

  if (isHead) {
    res.writeHead(200);
    res.end();
    return;
  }

  const stream = fs.createReadStream(filePath);
  stream.on('error', () => {
    if (!res.headersSent) {
      sendText(res, 500, 'Internal Server Error\n', false);
    } else {
      res.destroy();
    }
  });

  if (shouldGzip) {
    res.setHeader('Content-Encoding', 'gzip');
    res.writeHead(200);
    const gzip = zlib.createGzip({ level: zlib.constants.Z_DEFAULT_COMPRESSION });
    gzip.on('error', () => res.destroy());
    stream.pipe(gzip).pipe(res);
  } else {
    res.writeHead(200);
    stream.pipe(res);
  }
}

function resolveSafePath(pathname) {
  const normalized = path.posix.normalize(pathname);
  const relative = normalized.startsWith('/') ? normalized.slice(1) : normalized;
  const resolved = path.resolve(ROOT_DIR, relative);
  if (resolved !== ROOT_DIR && !resolved.startsWith(ROOT_DIR + path.sep)) {
    return null;
  }
  return resolved;
}

const server = http.createServer((req, res) => {
  const method = req.method ?? 'GET';
  const isHead = method === 'HEAD';
  if (method !== 'GET' && !isHead) {
    res.setHeader('Allow', 'GET, HEAD');
    sendText(res, 405, 'Method Not Allowed\n', false);
    return;
  }

  let pathname;
  try {
    const reqUrl = new URL(req.url ?? '/', `http://${req.headers.host ?? 'localhost'}`);
    pathname = decodeURIComponent(reqUrl.pathname);
  } catch {
    sendText(res, 400, 'Bad Request\n', isHead);
    return;
  }

  if (pathname === '/healthz') {
    sendText(res, 200, 'ok\n', isHead);
    return;
  }

  if (pathname.includes('\0')) {
    sendText(res, 400, 'Bad Request\n', isHead);
    return;
  }

  const effectivePath = pathname === '/' ? '/index.html' : pathname;
  const candidatePath = resolveSafePath(effectivePath);
  if (!candidatePath) {
    sendText(res, 403, 'Forbidden\n', isHead);
    return;
  }

  fs.stat(candidatePath, (err, stats) => {
    if (!err && stats.isFile()) {
      serveFile(req, res, candidatePath, effectivePath, isHead);
      return;
    }

    if (!err && stats.isDirectory()) {
      const indexInDir = path.join(candidatePath, 'index.html');
      fs.stat(indexInDir, (indexErr, indexStats) => {
        if (!indexErr && indexStats.isFile()) {
          serveFile(req, res, indexInDir, '/index.html', isHead);
          return;
        }
        sendText(res, 404, 'Not Found\n', isHead);
      });
      return;
    }

    if (path.posix.extname(effectivePath) === '') {
      const spaIndex = path.join(ROOT_DIR, 'index.html');
      fs.stat(spaIndex, (spaErr, spaStats) => {
        if (!spaErr && spaStats.isFile()) {
          serveFile(req, res, spaIndex, '/index.html', isHead);
          return;
        }
        sendText(res, 404, 'Not Found\n', isHead);
      });
      return;
    }

    sendText(res, 404, 'Not Found\n', isHead);
  });
});

server.listen(PORT, HOST, () => {
  console.log(`Serving Flutter web app from ${ROOT_DIR} on http://${HOST}:${PORT}`);
});

function shutdown() {
  server.close(() => {
    process.exit(0);
  });
  setTimeout(() => {
    process.exit(0);
  }, 5000).unref();
}

process.on('SIGTERM', shutdown);
process.on('SIGINT', shutdown);
