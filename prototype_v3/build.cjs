const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const root = __dirname;
const app = fs.readFileSync(path.join(root, 'app.js'), 'utf8');
new vm.Script(app, { filename: 'app.js' });
const source = fs.readFileSync(path.join(root, 'prototype.fragment.html'), 'utf8').replace('__TRAVELOG_APP__', app);
const image = fs.readFileSync(path.join(root, 'assets/travel-covers.webp')).toString('base64');
const inline = source.replace('__TRAVEL_COVERS__', 'data:image/webp;base64,' + image);
// Pass an optional output directory when an inline conversation preview is needed.
const previewDir = process.argv[2] ? path.resolve(process.argv[2]) : null;
if (previewDir) {
  fs.mkdirSync(previewDir, { recursive: true });
  fs.writeFileSync(path.join(previewDir, 'travelog-prototype.html'), inline);
}
const html = '<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light"><title>旅账 · 高保真交互样稿</title><style>body{margin:0;padding:24px 18px;background:#eff1f4}main{max-width:1240px;margin:auto}@media(max-width:430px){body{padding:0;background:#fff}}</style><script src="assets/lucide.min.js"></script></head><body><main>' + source.replace('__TRAVEL_COVERS__','assets/travel-covers.webp') + '</main></body></html>';
fs.writeFileSync(path.join(root, 'index.html'), html);
const script = source.match(/<script>([\s\S]*?)<\/script>/)[1];
new vm.Script(script, { filename: 'prototype.fragment.html' });
console.log(JSON.stringify({ inline: previewDir ? path.join(previewDir, 'travelog-prototype.html') : null, bytes: Buffer.byteLength(inline), preview: path.join(root, 'index.html') }));
