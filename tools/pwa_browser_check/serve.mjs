// 測試用靜態伺服器（HTTP/1.1）：node serve.mjs <資料夾> <埠>；teachers.js 延遲 2.5 秒模擬慢網路
import http from 'node:http'; import fs from 'node:fs'; import path from 'node:path';
const root = process.argv[2], port = +process.argv[3];
const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.webmanifest': 'application/manifest+json', '.css': 'text/css' };
const server = http.createServer((req, res) => {
  const f = path.join(root, decodeURIComponent(req.url.split('?')[0]).replace(/^\/+/, '') || 'index.html');
  const delay = /teachers\.js$/.test(f) ? 2500 : 0;
  setTimeout(() => fs.readFile(f, (e, b) => {
    if (e) { res.writeHead(404); return res.end(); }
    res.writeHead(200, { 'Content-Type': types[path.extname(f)] || 'application/octet-stream', 'Content-Length': b.length, 'Cache-Control': 'no-cache' });
    res.end(b);
  }), delay);
}).listen(port, '127.0.0.1', () => console.log('PORT:' + server.address().port));
