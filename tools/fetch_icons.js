// 从 lib/core/icons.dart 提取全部 emoji 图标清单，从 jsDelivr 下载
// twemoji PNG 到 assets/icons/（统一风格的彩色图标库）。
// 用法：node tools/fetch_icons.js
const fs = require('fs');
const path = require('path');
const https = require('https');

const projectRoot = path.join(__dirname, '..');
const source = path.join(projectRoot, 'lib', 'core', 'icons.dart');
const outDir = path.join(projectRoot, 'assets', 'icons');

const isEmojiChar = (cp) =>
  (cp >= 0x1f000 && cp <= 0x1faff) || // 大部分 emoji
  (cp >= 0x2000 && cp < 0x3000) || // 标点/箭头/货币符号
  (cp >= 0x2190 && cp <= 0x21ff) || // 箭头
  (cp >= 0x2300 && cp <= 0x23ff) || // 技术符号（⌚）
  (cp >= 0x2600 && cp <= 0x27bf) || // 杂项符号（☕❤️⭐）
  (cp >= 0x2b00 && cp <= 0x2bff) || // 符号
  cp === 0xfe0f; // 变体选择器

const text = fs.readFileSync(source, 'utf8');
const candidates = [...text.matchAll(/'([^']*)'/g)].map((m) => m[1]);
const emojis = [
  ...new Set(
    candidates.filter(
      (s) =>
        s.length > 0 &&
        s.length <= 8 &&
        [...s].every((ch) => isEmojiChar(ch.codePointAt(0))),
    ),
  ),
];

const filenameOf = (emoji) =>
  [...emoji]
    .map((ch) => ch.codePointAt(0))
    .filter((cp) => cp !== 0xfe0f)
    .map((cp) => cp.toString(16))
    .join('') + '.png';

const base = 'https://cdn.jsdelivr.net/gh/twitter/twemoji@14.0.2/assets/72x72/';

function download(url, dest) {
  return new Promise((resolve) => {
    const file = fs.createWriteStream(dest);
    const req = https.get(
      url,
      {
        headers: {
          'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        },
      },
      (res) => {
        if (res.statusCode !== 200) {
          file.close();
          fs.unlink(dest, () => {});
          resolve(false);
          return;
        }
        res.pipe(file);
        file.on('finish', () => file.close(() => resolve(true)));
      },
    );
    req.setTimeout(15000, () => {
      req.destroy();
      file.close();
      fs.unlink(dest, () => {});
      resolve(false);
    });
    req.on('error', () => resolve(false));
  });
}

(async () => {
  fs.mkdirSync(outDir, { recursive: true });
  const failed = [];
  let ok = 0;
  // 串行 + 小并发，避免打爆 CDN
  const queue = [...emojis];
  const workers = Array.from({ length: 5 }, async () => {
    while (queue.length) {
      const emoji = queue.shift();
      const name = filenameOf(emoji);
      const dest = path.join(outDir, name);
      if (fs.existsSync(dest) && fs.statSync(dest).size > 0) {
        ok++;
        continue;
      }
      const success = await download(base + name, dest);
      if (success) ok++;
      else failed.push(`${emoji} (${name})`);
    }
  });
  await Promise.all(workers);
  console.log(`done: ${ok}/${emojis.length} icons downloaded to assets/icons/`);
  if (failed.length) {
    console.log('failed:');
    failed.forEach((f) => console.log('  ' + f));
    process.exitCode = 1;
  }
})();
