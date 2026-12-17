// JobsDeviceInfo · Created by Jobs.
import { build } from 'esbuild';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const root = fileURLToPath(new URL('../', import.meta.url));
const web = path.join(root, '代码/项目代码/前端/Web/JavaScript');
const cloudflare = path.join(root, '部署/Cloudflare');

function checkFile(file) {
  const info = fs.lstatSync(file);
  if (!info.isFile() || info.nlink !== 1) {
    throw new Error(`拒绝读取或覆盖非独立普通文件：${file}`);
  }
}

export function readSource(file) {
  checkFile(file);
  return fs.readFileSync(file);
}

// 两个上传目录都只允许本次清单内的文件，避免把源码、临时文件或链接打包。
export function writeBundle(directory, files) {
  const output = path.join(root, directory);
  try {
    fs.mkdirSync(output, { mode: 0o755 });
  } catch (error) {
    if (error.code !== 'EEXIST') throw error;
  }
  if (!fs.lstatSync(output).isDirectory()) throw new Error(`${directory} 必须是项目内真实目录。`);
  for (const name of fs.readdirSync(output)) {
    if (!files.has(name)) throw new Error(`${directory} 存在未知文件，停止以免误上传。`);
    checkFile(path.join(output, name));
  }
  for (const [name, content] of files) {
    fs.writeFileSync(path.join(output, name), content, {
      flag: fs.constants.O_WRONLY | fs.constants.O_CREAT | fs.constants.O_TRUNC | fs.constants.O_NOFOLLOW,
      mode: 0o644
    });
  }
}

export async function buildAssets() {
  const files = new Map();
  for (const name of ['index.html', 'styles.css', 'app.js', 'device-capabilities.js', 'device-preview.svg']) {
    files.set(name, readSource(path.join(web, name)));
  }
  files.set('icon.png', readSource(path.join(root, 'icon.png')));
  files.set('public-site.json', readSource(path.join(cloudflare, 'public-site.json')));
  const result = await build({
    absWorkingDir: web,
    entryPoints: { 'qr-code': 'qr-entry.mjs', 'device-scene': 'device-scene.js' },
    outdir: path.join(root, '.web-build'),
    write: false,
    bundle: true,
    format: 'esm',
    platform: 'browser',
    target: 'es2020',
    minify: true,
    legalComments: 'inline',
    banner: { js: '/*! Third-party licenses: /vendor-licenses.txt */' }
  });
  for (const file of result.outputFiles) files.set(path.basename(file.path), file.contents);
  let licenses = '二维码编码与三维渲染均在浏览器本地执行。\n\n';
  for (const [name, license] of [['qrcode', 'license'], ['dijkstrajs', 'LICENSE.md'], ['three', 'LICENSE']]) {
    licenses += `${name}\n${fs.readFileSync(path.join(root, 'node_modules', name, license), 'utf8')}\n\n`;
  }
  files.set('vendor-licenses.txt', licenses);
  writeBundle('.web-build', files);
  console.log('✔ 已构建网页、二维码、Three.js 场景及许可说明。');
  return files;
}

if (process.argv[1] && fs.realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) await buildAssets();
