// 旅账 Web 原型静态服务器
// 用法：node scripts/serve_web.js [port]   （默认 8080）
const http = require('http');
const fs = require('fs');
const path = require('path');

const port = Number(process.argv[2] || 8080);
// 第三个参数可选：静态目录（相对项目根），默认 build/web
const root = path.join(__dirname, '..', process.argv[3] || 'build/web');

const types = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript',
  '.mjs': 'application/javascript',
  '.css': 'text/css',
  '.wasm': 'application/wasm',
  '.json': 'application/json',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.otf': 'font/otf',
  '.ttf': 'font/ttf',
  '.ico': 'image/x-icon',
  '.map': 'application/json',
};

http
  .createServer((req, res) => {
    let urlPath = decodeURIComponent(req.url.split('?')[0]);
    if (urlPath === '/') urlPath = '/index.html';
    // 原型阶段禁用 Service Worker：它会把失败的旧响应缓存住，
    // 导致修复后的资源一直加载不出来。返回 404 阻止其注册。
    if (urlPath.includes('flutter_service_worker.js')) {
      res.writeHead(404);
      res.end('service worker disabled for prototype');
      return;
    }
    const file = path.join(root, path.normalize(urlPath));
    if (!file.startsWith(root)) {
      res.writeHead(403);
      res.end('forbidden');
      return;
    }
    fs.readFile(file, (err, data) => {
      if (err) {
        res.writeHead(404);
        res.end('not found');
        return;
      }
      res.writeHead(200, {
        'Content-Type': types[path.extname(file).toLowerCase()] || 'application/octet-stream',
        'Cache-Control': 'no-store',
        // Flutter wasm (skwasm) 需要跨源隔离环境
        'Cross-Origin-Opener-Policy': 'same-origin',
        'Cross-Origin-Embedder-Policy': 'credentialless',
      });
      res.end(data);
    });
  })
  .listen(port, () => {
    console.log(`travelog prototype serving at http://localhost:${port}`);
  });
